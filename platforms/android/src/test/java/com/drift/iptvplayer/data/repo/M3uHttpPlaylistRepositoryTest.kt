package com.drift.iptvplayer.data.repo

import kotlinx.coroutines.test.runTest
import okhttp3.OkHttpClient
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.BufferedReader
import java.io.File
import java.io.FileInputStream
import java.io.InputStreamReader
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.nio.charset.StandardCharsets
import java.security.KeyStore
import java.security.SecureRandom
import java.security.cert.X509Certificate
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import javax.net.ssl.KeyManagerFactory
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLServerSocket
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager
import kotlin.io.path.createTempDirectory

class M3uHttpPlaylistRepositoryTest {
    private val playlist = """
        #EXTM3U
        #EXTINF:-1 group-title="News",Live News
        https://example.test/live/news.m3u8
        #EXTINF:-1 group-title="Films",Movie
        https://example.test/movie/user/pass/123.mp4
    """.trimIndent()

    @Test
    fun `loads an HTTP M3U playlist`() = runTest {
        withServer { server ->
            server.route("/list.m3u", 200, playlist)
            val snapshot = M3uPlaylistRepository("${server.base}/list.m3u", client()).fetch(null, null) {}
            assertEquals(2, snapshot.channels.size)
            assertEquals("Live News", snapshot.channels[0].name)
        }
    }

    @Test
    fun `loads an HTTPS M3U playlist`() = runTest {
        TinyHttpsServer().use { server ->
            server.start()
            server.route("/list.m3u", 200, playlist)
            val snapshot = M3uPlaylistRepository("${server.base}/list.m3u", trustingClient()).fetch(null, null) {}
            assertEquals(2, snapshot.channels.size)
            assertEquals("Live News", snapshot.channels[0].name)
        }
    }

    @Test
    fun `loads an M3U8 playlist after an HTTP redirect`() = runTest {
        withServer { server ->
            server.redirect("/start.m3u8", "${server.base}/final.m3u8")
            server.route("/final.m3u8", 200, playlist)
            val snapshot = M3uPlaylistRepository("${server.base}/start.m3u8", client()).fetch(null, null) {}
            assertEquals(2, snapshot.channels.size)
        }
    }

    @Test
    fun `rejects empty and malformed playlist bodies`() = runTest {
        withServer { server ->
            server.route("/empty.m3u", 200, "")
            server.route("/malformed.m3u", 200, "not a playlist")
            val empty = M3uPlaylistRepository("${server.base}/empty.m3u", client()).fetch(null, null) {}
            assertTrue(empty.channels.isEmpty())
            val malformed = M3uPlaylistRepository("${server.base}/malformed.m3u", client()).fetch(null, null) {}
            assertTrue(malformed.channels.isEmpty())
        }
    }

    @Test
    fun `rejects HTTP error responses`() = runTest {
        withServer { server ->
            server.route("/missing.m3u", 404, "missing")
            val failure = runCatching {
                M3uPlaylistRepository("${server.base}/missing.m3u", client()).fetch(null, null) {}
            }.exceptionOrNull()
            assertTrue(failure?.message?.contains("404") == true)
        }
    }

    private fun client(): OkHttpClient =
        OkHttpClient.Builder()
            .followRedirects(true)
            .followSslRedirects(true)
            .connectTimeout(5, TimeUnit.SECONDS)
            .readTimeout(5, TimeUnit.SECONDS)
            .build()

    private fun trustingClient(): OkHttpClient {
        val trustAll = object : X509TrustManager {
            override fun checkClientTrusted(chain: Array<X509Certificate>, authType: String) = Unit
            override fun checkServerTrusted(chain: Array<X509Certificate>, authType: String) = Unit
            override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
        }
        val ssl = SSLContext.getInstance("TLS")
        ssl.init(null, arrayOf<TrustManager>(trustAll), SecureRandom())
        return client().newBuilder()
            .sslSocketFactory(ssl.socketFactory, trustAll)
            .hostnameVerifier { _, _ -> true }
            .build()
    }

    private suspend fun withServer(block: suspend (TinyHttpServer) -> Unit) {
        TinyHttpServer().use { server ->
            server.start()
            block(server)
        }
    }

    private class TinyHttpServer : AutoCloseable {
        private val socket = ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"))
        private val running = AtomicBoolean(false)
        private val executor = Executors.newCachedThreadPool()
        private val routes = mutableMapOf<String, Response>()
        val base: String = "http://127.0.0.1:${socket.localPort}"

        fun start() {
            running.set(true)
            executor.execute {
                while (running.get()) {
                    val client = runCatching { socket.accept() }.getOrNull() ?: break
                    executor.execute { serve(client) }
                }
            }
        }

        fun route(path: String, status: Int, body: String) {
            routes[path] = Response(status, body, null)
        }

        fun redirect(path: String, location: String) {
            routes[path] = Response(302, "", location)
        }

        private fun serve(client: Socket) {
            client.use { connection ->
                val reader = BufferedReader(InputStreamReader(connection.getInputStream(), StandardCharsets.US_ASCII))
                val requestLine = reader.readLine().orEmpty()
                while (true) {
                    val header = reader.readLine() ?: break
                    if (header.isEmpty()) break
                }
                val path = requestLine.split(" ").getOrNull(1)?.substringBefore("?") ?: "/"
                val response = routes[path] ?: Response(404, "missing", null)
                val bodyBytes = response.body.toByteArray(StandardCharsets.UTF_8)
                val headers = buildString {
                    append("HTTP/1.1 ${response.status} ${reason(response.status)}\r\n")
                    append("Content-Type: audio/x-mpegurl\r\n")
                    append("Content-Length: ${bodyBytes.size}\r\n")
                    append("Connection: close\r\n")
                    if (response.location != null) append("Location: ${response.location}\r\n")
                    append("\r\n")
                }
                connection.getOutputStream().use { output ->
                    output.write(headers.toByteArray(StandardCharsets.US_ASCII))
                    output.write(bodyBytes)
                    output.flush()
                }
            }
        }

        override fun close() {
            running.set(false)
            runCatching { socket.close() }
            executor.shutdownNow()
        }

        private fun reason(status: Int): String = when (status) {
            200 -> "OK"
            302 -> "Found"
            404 -> "Not Found"
            else -> "Error"
        }

        private data class Response(val status: Int, val body: String, val location: String?)
    }

    private class TinyHttpsServer : AutoCloseable {
        private val material = localCertificate()
        private val socket: SSLServerSocket
        private val running = AtomicBoolean(false)
        private val executor = Executors.newCachedThreadPool()
        private val routes = mutableMapOf<String, Pair<Int, String>>()
        val base: String

        init {
            val keys = KeyManagerFactory.getInstance(KeyManagerFactory.getDefaultAlgorithm())
            keys.init(material.keyStore, material.password)
            val ssl = SSLContext.getInstance("TLS")
            ssl.init(keys.keyManagers, null, SecureRandom())
            socket = ssl.serverSocketFactory.createServerSocket(0, 50, InetAddress.getByName("127.0.0.1")) as SSLServerSocket
            base = "https://127.0.0.1:${socket.localPort}"
        }

        fun start() {
            running.set(true)
            executor.execute {
                while (running.get()) {
                    val client = runCatching { socket.accept() }.getOrNull() ?: break
                    executor.execute { serve(client) }
                }
            }
        }

        fun route(path: String, status: Int, body: String) {
            routes[path] = status to body
        }

        private fun serve(client: Socket) {
            client.use { connection ->
                val reader = BufferedReader(InputStreamReader(connection.getInputStream(), StandardCharsets.US_ASCII))
                val requestLine = reader.readLine().orEmpty()
                while (true) {
                    val header = reader.readLine() ?: break
                    if (header.isEmpty()) break
                }
                val path = requestLine.split(" ").getOrNull(1)?.substringBefore("?") ?: "/"
                val (status, body) = routes[path] ?: (404 to "missing")
                val bodyBytes = body.toByteArray(StandardCharsets.UTF_8)
                val headers = "HTTP/1.1 $status ${if (status == 200) "OK" else "Not Found"}\r\n" +
                    "Content-Type: audio/x-mpegurl\r\nContent-Length: ${bodyBytes.size}\r\nConnection: close\r\n\r\n"
                connection.getOutputStream().use { output ->
                    output.write(headers.toByteArray(StandardCharsets.US_ASCII))
                    output.write(bodyBytes)
                    output.flush()
                }
            }
        }

        override fun close() {
            running.set(false)
            runCatching { socket.close() }
            executor.shutdownNow()
            material.directory.deleteRecursively()
        }

        private data class CertMaterial(val directory: File, val keyStore: KeyStore, val password: CharArray)

        companion object {
            private fun localCertificate(): CertMaterial {
                val directory = createTempDirectory("drift-https-").toFile()
                val password = "drift-test".toCharArray()
                val key = File(directory, "key.pem")
                val cert = File(directory, "cert.pem")
                val p12 = File(directory, "cert.p12")
                check(
                    ProcessBuilder(
                        "openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                        "-keyout", key.path, "-out", cert.path, "-days", "1", "-subj", "/CN=127.0.0.1",
                    ).start().waitFor() == 0,
                )
                check(
                    ProcessBuilder(
                        "openssl", "pkcs12", "-export", "-inkey", key.path, "-in", cert.path,
                        "-out", p12.path, "-passout", "pass:drift-test",
                    ).start().waitFor() == 0,
                )
                val keyStore = KeyStore.getInstance("PKCS12")
                FileInputStream(p12).use { keyStore.load(it, password) }
                return CertMaterial(directory, keyStore, password)
            }
        }
    }
}
