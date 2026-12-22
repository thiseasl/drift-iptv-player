package com.drift.iptvplayer.data.settings

import android.util.Log
import com.drift.iptvplayer.IptvApp
import com.drift.iptvplayer.R
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.Inet4Address
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.net.URLDecoder
import java.security.SecureRandom
import java.util.Base64

/**
 * Tiny LAN web server so the source can be typed on a phone instead of with the remote.
 * The TV shows a QR code to `http://<tv-ip>:<port>/<token>`; the phone gets a form, and
 * a submit lands in [submission] for the settings screen to pick up. The random token
 * keeps other devices on the network from stumbling onto the form. Runs only while a
 * screen that shows the QR is open (reference counted via [start]/[stop]).
 */
object PhoneSetupServer {

    data class Submission(
        val type: String,
        val m3uUrl: String,
        val host: String,
        val username: String,
        val password: String,
        val expirationDate: String? = null,
    )

    private val _submission = MutableStateFlow<Submission?>(null)
    /** Latest form sent from a phone; consume with [consume] once applied. */
    val submission: StateFlow<Submission?> = _submission.asStateFlow()

    private var socket: ServerSocket? = null
    private var thread: Thread? = null
    private var users = 0
    private var token: String = ""

    /** Starts (or joins) the server; returns the URL to encode in the QR, or null offline. */
    @Synchronized
    fun start(): String? {
        users++
        val address = lanAddress() ?: return null
        if (socket == null) {
            token = newToken()
            val server = runCatching { ServerSocket(0) }.getOrElse {
                Log.w(TAG, "could not open server socket", it)
                return null
            }
            socket = server
            thread = Thread({ acceptLoop(server) }, "phone-setup").apply {
                isDaemon = true
                start()
            }
        }
        return "http://$address:${socket!!.localPort}/$token"
    }

    @Synchronized
    fun stop() {
        users = (users - 1).coerceAtLeast(0)
        if (users > 0) return
        runCatching { socket?.close() }
        socket = null
        thread = null
    }

    fun consume() {
        _submission.value = null
    }

    val isRunning: Boolean get() = socket != null

    private fun acceptLoop(server: ServerSocket) {
        while (!server.isClosed) {
            val client = runCatching { server.accept() }.getOrNull() ?: break
            runCatching { client.use { handle(it) } }
                .onFailure { Log.w(TAG, "request failed", it) }
        }
    }

    private fun handle(client: Socket) {
        client.soTimeout = 10_000
        val reader = BufferedReader(InputStreamReader(client.getInputStream(), Charsets.UTF_8))
        val requestLine = reader.readLine() ?: return
        val parts = requestLine.split(" ")
        val method = parts.getOrNull(0).orEmpty()
        val path = parts.getOrNull(1).orEmpty().substringBefore('?').trim('/')
        var contentLength = 0
        while (true) {
            val line = reader.readLine() ?: break
            if (line.isEmpty()) break
            if (line.startsWith("Content-Length:", ignoreCase = true)) {
                contentLength = line.substringAfter(':').trim().toIntOrNull() ?: 0
            }
        }
        val out = client.getOutputStream()
        fun respond(status: String, html: String) {
            val bytes = html.toByteArray(Charsets.UTF_8)
            out.write(
                ("HTTP/1.1 $status\r\nContent-Type: text/html; charset=utf-8\r\n" +
                    "Content-Length: ${bytes.size}\r\nConnection: close\r\n\r\n").toByteArray(),
            )
            out.write(bytes)
            out.flush()
        }
        fun respondImage(status: String, bytes: ByteArray) {
            out.write(
                ("HTTP/1.1 $status\r\nContent-Type: image/jpeg\r\n" +
                    "Content-Length: ${bytes.size}\r\nCache-Control: public, max-age=300\r\n" +
                    "Connection: close\r\n\r\n").toByteArray(),
            )
            out.write(bytes)
            out.flush()
        }
        if (method == "GET" && path == "$token/logo.jpg") {
            val logo = runCatching {
                IptvApp.get().resources.openRawResource(R.raw.drift_logo_web).use { it.readBytes() }
            }.getOrNull()
            if (logo == null) respond("404 Not Found", page("<p>${copy(R.string.phone_setup_logo_unavailable)}</p>"))
            else respondImage("200 OK", logo)
            return
        }
        if (path != token) {
            respond("404 Not Found", page("<p>${copy(R.string.phone_setup_not_found)}</p>"))
            return
        }
        when (method) {
            "GET" -> respond("200 OK", page(""))
            "POST" -> {
                val body = CharArray(contentLength.coerceIn(0, 16_384))
                var read = 0
                while (read < body.size) {
                    val n = reader.read(body, read, body.size - read)
                    if (n < 0) break
                    read += n
                }
                val fields = parseForm(String(body, 0, read))
                _submission.value = Submission(
                    type = fields["type"].orEmpty().ifBlank { "xtream" },
                    m3uUrl = fields["m3u"].orEmpty().trim(),
                    host = fields["host"].orEmpty().trim(),
                    username = fields["username"].orEmpty().trim(),
                    password = fields["password"].orEmpty(),
                    expirationDate = fields["expires"].orEmpty().ifBlank { null },
                )
                respond("200 OK", page("<div class=\"notice\" style=\"margin:12px 0 20px\"><strong>${copy(R.string.phone_setup_sent)}</strong> ${copy(R.string.phone_setup_sent_detail)}</div>"))
            }
            else -> respond("405 Method Not Allowed", page("<p>${copy(R.string.phone_setup_method_unsupported)}</p>"))
        }
    }

    internal fun parseForm(body: String): Map<String, String> = body.split('&')
        .mapNotNull { pair ->
            val key = pair.substringBefore('=', "")
            if (key.isEmpty()) null
            else URLDecoder.decode(key, "UTF-8") to URLDecoder.decode(pair.substringAfter('=', ""), "UTF-8")
        }
        .toMap()

    private fun lanAddress(): String? = runCatching {
        NetworkInterface.getNetworkInterfaces().toList()
            .filter { it.isUp && !it.isLoopback }
            .flatMap { it.inetAddresses.toList() }
            .filterIsInstance<Inet4Address>()
            .firstOrNull { it.isSiteLocalAddress }
            ?.hostAddress
    }.getOrNull()

    private fun newToken(): String {
        val bytes = ByteArray(18).also { SecureRandom().nextBytes(it) }
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes)
    }

    private fun copy(id: Int): String = html(IptvApp.get().getString(id))

    private fun html(value: String): String = value
        .replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace("\"", "&quot;")

    private fun pageLanguage(): String = java.util.Locale.getDefault().language.ifBlank { "en" }

    private fun page(content: String) = """
        <!doctype html><html lang="${pageLanguage()}"><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width,initial-scale=1">
        <meta name="theme-color" content="#080b1b">
        <title>${copy(R.string.phone_setup_page_title)}</title>
        <style>
          :root{color-scheme:dark;--bg:#080b1b;--panel:#11182d;--panel2:#17213b;--line:#253252;--text:#f4f7ff;--muted:#a8b3cf;--cyan:#16d9ff;--blue:#2977ff;--violet:#9a52ff}
          *{box-sizing:border-box}body{font-family:Inter,system-ui,-apple-system,sans-serif;background:radial-gradient(ellipse at 75% -15%,#182456 0,transparent 45%),var(--bg);color:var(--text);margin:0;min-height:100vh}
          .wrap{max-width:1160px;margin:auto;padding:0 26px 48px}.utility{display:flex;justify-content:flex-end;gap:22px;padding:13px 0;color:var(--muted);font-size:12px;border-bottom:1px solid #ffffff12}.utility a,.footerlinks a{color:inherit;text-decoration:none}.utility a:hover,.footerlinks a:hover{color:var(--cyan)}.top{display:flex;align-items:center;justify-content:space-between;gap:18px;padding:18px 0 13px}.brand{display:flex;align-items:center;gap:11px;font-size:23px;font-weight:850;letter-spacing:.1em}.brand-logo{width:46px;height:46px;object-fit:cover;border-radius:10px;background:#080b1b}.tag{color:var(--muted);font-size:13px}.nav{display:flex;gap:7px;overflow:auto;border-bottom:1px solid #ffffff18;padding:7px 0 14px}.nav a{white-space:nowrap;color:var(--muted);text-decoration:none;padding:10px 15px;border:1px solid transparent;border-radius:8px;font-size:14px}.nav a.active,.nav a:hover{color:white;background:#151e37;border-color:#26395b}.page{display:none}.page.active{display:block}.hero{padding:48px 0 22px;max-width:820px}.eyebrow{color:var(--cyan);font-size:12px;font-weight:800;letter-spacing:.18em;text-transform:uppercase}.hero h1{font-size:clamp(34px,6vw,58px);line-height:1.04;letter-spacing:-.045em;margin:15px 0}.hero p,.muted{color:var(--muted);line-height:1.65}.gradient{background:linear-gradient(90deg,#fff,var(--cyan),#a99aff);background-clip:text;color:transparent}.actions{display:flex;gap:11px;flex-wrap:wrap;margin-top:23px}.btn{display:inline-flex;justify-content:center;align-items:center;gap:8px;border:0;border-radius:9px;padding:13px 18px;background:linear-gradient(100deg,#167cff,#6b56ff);color:white;text-decoration:none;font-weight:750;cursor:pointer;font-size:14px}.btn.secondary{background:#151e37;border:1px solid var(--line)}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:13px;margin:15px 0 28px}.card{background:linear-gradient(145deg,#141d35,#10172b);border:1px solid var(--line);border-radius:12px;padding:20px}.card h3{margin:8px 0}.icon{font-size:23px;color:var(--cyan)}h1{font-size:32px;margin:18px 0 8px}h2{font-size:23px;margin:12px 0}.section{max-width:860px;padding:16px 0 30px}.formbox{max-width:760px;background:#11182def;border:1px solid var(--line);border-radius:12px;padding:22px;margin-top:18px}.switch{display:flex;gap:8px;margin:0 0 14px}.switch label{margin:0!important;padding:10px 12px;border:1px solid var(--line);border-radius:9px;display:flex;align-items:center;gap:7px;cursor:pointer}.fields{display:grid;grid-template-columns:1fr 1fr;gap:0 14px}.field{min-width:0}.field.full{grid-column:1/-1}label{display:block;margin:13px 0 6px;color:#c5cee3;font-size:13px;font-weight:650}input[type=text],input[type=password],input[type=url],input[type=email],input[type=date],select,textarea{width:100%;padding:12px 13px;border-radius:8px;border:1px solid #2b3a5b;background:#0b1122;color:white;font:inherit;font-size:14px;outline:none}input:focus,select:focus,textarea:focus{border-color:var(--cyan)}.note{font-size:12px;color:var(--muted);line-height:1.55}.notice{border-left:3px solid var(--cyan);background:#102039;padding:14px 16px;border-radius:0 9px 9px 0;color:#ced8ef;font-size:13px;line-height:1.55}.pill{display:inline-block;background:#122a3a;color:#87edff;border:1px solid #1c526a;padding:5px 9px;border-radius:99px;font-size:11px;font-weight:800}.faq details{padding:15px 0;border-bottom:1px solid var(--line)}.faq summary{cursor:pointer;font-weight:750}.faq p{color:var(--muted);line-height:1.6}.foot{border-top:1px solid #ffffff12;padding-top:20px;margin-top:35px;color:#8290af;font-size:12px;line-height:1.7}.footerlinks{display:flex;gap:20px;margin-bottom:10px}.hidden{display:none!important}@media(max-width:600px){.wrap{padding:0 16px 35px}.top{align-items:flex-start}.tag{display:none}.hero{padding:30px 0 18px}.fields{grid-template-columns:1fr}.field.full{grid-column:auto}.formbox{padding:17px}.nav a{padding:9px 11px}.utility{gap:13px}}
        </style></head><body><div class="wrap">
        <div class="utility"><a href="#reseller">${copy(R.string.phone_setup_reseller)}</a><a href="#contact">${copy(R.string.phone_setup_contact)}</a><span>${html(IptvApp.get().getString(R.string.phone_setup_language, pageLanguage().uppercase()))}</span></div>
        <header class="top"><div class="brand"><img class="brand-logo" src="/$token/logo.jpg" alt="DRIFT logo"><span>DRIFT IPTV PLAYER</span></div><div class="tag">${copy(R.string.phone_setup_tag)}</div></header>
        <nav class="nav"><a href="#home">${copy(R.string.phone_setup_home)}</a><a href="#playlists">${copy(R.string.phone_setup_upload)}</a><a href="#activation">${copy(R.string.phone_setup_activation)}</a></nav>
        $content
        <main>
        <section class="page" id="home"><div class="hero"><div class="eyebrow">${copy(R.string.phone_setup_eyebrow)}</div><h1>${copy(R.string.phone_setup_hero).replace("DRIFT", "<span class=\"gradient\">DRIFT</span>")}</h1><p>${copy(R.string.phone_setup_hero_body)}</p><p class="muted">${copy(R.string.phone_setup_hero_note)}</p><div class="actions"><a class="btn" href="#playlists">${copy(R.string.phone_setup_upload)}</a><a class="btn secondary" href="#activation">${copy(R.string.phone_setup_device_activation)}</a></div></div><h2>${copy(R.string.phone_setup_available)}</h2><div class="grid"><div class="card"><div class="icon">▣</div><h3>${copy(R.string.phone_setup_available_on)}</h3><div class="muted">DRIFT IPTV PLAYER</div></div></div><div class="notice">${copy(R.string.phone_setup_player_only)}</div><h2 style="margin-top:30px">${copy(R.string.phone_setup_features)}</h2><div class="grid"><div class="card"><div class="icon">▤</div><h3>${copy(R.string.phone_setup_feature_browse)}</h3><div class="muted">${copy(R.string.phone_setup_feature_browse_body)}</div></div><div class="card"><div class="icon">⌕</div><h3>${copy(R.string.phone_setup_feature_search)}</h3><div class="muted">${copy(R.string.phone_setup_feature_search_body)}</div></div><div class="card"><div class="icon">◉</div><h3>${copy(R.string.phone_setup_feature_playlists)}</h3><div class="muted">${copy(R.string.phone_setup_feature_playlists_body)}</div></div><div class="card"><div class="icon">⚙</div><h3>${copy(R.string.phone_setup_feature_parental)}</h3><div class="muted">${copy(R.string.phone_setup_feature_parental_body)}</div></div></div><h2>${copy(R.string.phone_setup_ready)}</h2><p class="muted">${copy(R.string.phone_setup_ready_body)}</p><a class="btn" href="#playlists">${copy(R.string.phone_setup_upload_yours)}</a><h2 style="margin-top:28px">${copy(R.string.phone_setup_faq)}</h2><div class="faq"><details><summary>${copy(R.string.phone_setup_faq_include)}</summary><p>${copy(R.string.phone_setup_faq_include_body)}</p></details><details><summary>${copy(R.string.phone_setup_faq_add)}</summary><p>${copy(R.string.phone_setup_faq_add_body)}</p></details><details><summary>${copy(R.string.phone_setup_faq_activation)}</summary><p>${copy(R.string.phone_setup_faq_activation_body)}</p></details></div><div class="actions"><a class="btn secondary" href="#contact">${copy(R.string.phone_setup_contact)}</a><a class="btn secondary" href="#reseller">${copy(R.string.phone_setup_reseller_info)}</a></div></section>
        <section class="page section" id="playlists"><div class="eyebrow">${copy(R.string.phone_setup_playlist_setup)}</div><h1>${copy(R.string.phone_setup_send_title)}</h1><p class="muted">${copy(R.string.phone_setup_send_body)}</p><form class="formbox" method="post" id="sourceForm"><div class="switch"><label><input type="radio" name="type" value="xtream" checked> Xtream Codes</label><label><input type="radio" name="type" value="m3u"> M3U / M3U8</label></div><div class="fields"><div class="field full" id="xtreamHost"><label for="host">${copy(R.string.phone_setup_server_url)}</label><input type="url" id="host" name="host" placeholder="https://provider.example:8080" autocapitalize="off"></div><div class="field" id="xtreamUser"><label for="username">${copy(R.string.phone_setup_username)}</label><input type="text" id="username" name="username" autocomplete="username" autocapitalize="off"></div><div class="field" id="xtreamPass"><label for="password">${copy(R.string.phone_setup_password)}</label><input type="password" id="password" name="password" autocomplete="current-password"></div><div class="field full hidden" id="m3uField"><label for="m3u">${copy(R.string.phone_setup_playlist_url)}</label><input type="url" id="m3u" name="m3u" placeholder="https://provider.example/playlist.m3u" autocapitalize="off"></div><div class="field full"><label for="expires">${copy(R.string.phone_setup_expiry)}</label><input type="date" id="expires" name="expires"><span class="note">${copy(R.string.phone_setup_expiry_note)}</span></div></div><p class="note">${copy(R.string.phone_setup_credentials_note)}</p><button class="btn" type="submit">${copy(R.string.phone_setup_send_button)}</button></form></section>
        <section class="page section" id="activation"><div class="eyebrow">${copy(R.string.phone_setup_activation_step)}</div><h1>${copy(R.string.phone_setup_activate_title)}</h1><div class="actions"><span class="pill">${copy(R.string.phone_setup_playlist_setup)}</span><span class="pill">${copy(R.string.phone_setup_no_payment)}</span></div><div class="formbox"><h2>${copy(R.string.phone_setup_your_device)}</h2><p class="muted">${copy(R.string.phone_setup_linked)}</p><label><input type="checkbox" required> ${copy(R.string.phone_setup_understand)}</label><div class="notice">${copy(R.string.phone_setup_premium_note)}</div></div></section>
        <section class="page section" id="help"><div class="eyebrow">${copy(R.string.phone_setup_support)}</div><h1>${copy(R.string.phone_setup_help_title)}</h1><div class="faq"><details open><summary>${copy(R.string.phone_setup_faq_include)}</summary><p>${copy(R.string.phone_setup_faq_player)}</p></details><details><summary>${copy(R.string.phone_setup_faq_types)}</summary><p>${copy(R.string.phone_setup_faq_types_body)}</p></details><details><summary>${copy(R.string.phone_setup_faq_qr)}</summary><p>${copy(R.string.phone_setup_faq_qr_body)}</p></details><details><summary>${copy(R.string.phone_setup_faq_away)}</summary><p>${copy(R.string.phone_setup_faq_away_body)}</p></details><details><summary>${copy(R.string.phone_setup_faq_after)}</summary><p>${copy(R.string.phone_setup_faq_after_body)}</p></details><details><summary>${copy(R.string.phone_setup_faq_help)}</summary><p>${copy(R.string.phone_setup_faq_help_body)}</p></details></div></section>
        <section class="page section" id="about"><div class="eyebrow">${copy(R.string.phone_setup_about)}</div><h1>${copy(R.string.phone_setup_disclaimer)}</h1><h2>${copy(R.string.phone_setup_only_player)}</h2><p class="muted">${copy(R.string.phone_setup_only_player_body)}</p><div class="card"><h3>${copy(R.string.phone_setup_privacy_basics)}</h3><p class="muted">${copy(R.string.phone_setup_privacy_body)}</p></div><h2>${copy(R.string.phone_setup_terms)}</h2><p class="muted">${copy(R.string.phone_setup_terms_body)}</p></section>
        <section class="page section" id="reseller"><div class="eyebrow">${copy(R.string.phone_setup_partners)}</div><h1>${copy(R.string.phone_setup_reseller_info)}</h1><p class="muted">${copy(R.string.phone_setup_reseller_body)}</p><div class="notice">${copy(R.string.phone_setup_reseller_note)}</div></section>
        <section class="page section" id="contact"><div class="eyebrow">${copy(R.string.phone_setup_support)}</div><h1>${copy(R.string.phone_setup_contact_title)}</h1><p class="muted">${copy(R.string.phone_setup_contact_body)}</p><div class="notice">${copy(R.string.phone_setup_contact_note)}</div></section>
        </main><footer class="foot"><div class="footerlinks"><a href="#about">${copy(R.string.phone_setup_terms)}</a><a href="#about">${copy(R.string.phone_setup_privacy)}</a><a href="#contact">${copy(R.string.phone_setup_contact_short)}</a></div>${copy(R.string.phone_setup_footer)}</footer></div>
        <script>(function(){const links=[...document.querySelectorAll('.nav a')],pages=[...document.querySelectorAll('.page')];function show(){let id=location.hash.slice(1)||'playlists';if(!document.getElementById(id)?.classList.contains('page'))id='playlists';pages.forEach(p=>p.classList.toggle('active',p.id===id));links.forEach(a=>a.classList.toggle('active',a.hash==='#'+id));}window.addEventListener('hashchange',show);show();const radios=[...document.querySelectorAll('input[name=type]')];function type(){let m=radios.find(r=>r.checked)?.value==='m3u';['xtreamHost','xtreamUser','xtreamPass'].forEach(id=>document.getElementById(id).classList.toggle('hidden',m));document.getElementById('m3uField').classList.toggle('hidden',!m);document.getElementById('host').required=!m;document.getElementById('username').required=!m;document.getElementById('password').required=!m;document.getElementById('m3u').required=m}radios.forEach(r=>r.addEventListener('change',type));type()})();</script>
        </body></html>
    """.trimIndent()

    private const val TAG = "PhoneSetupServer"
}
