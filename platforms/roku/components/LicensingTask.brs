sub init()
    m.top.functionName = "runTask"
end sub

sub runTask()
    result = {
        deviceId: ""
        databaseDeviceId: ""
        activationUrl: ""
        status: ""
        error: ""
    }

    baseUrl = trimTrailingSlash(m.top.supabaseUrl)
    anonKey = m.top.anonKey
    if left(baseUrl, 8) <> "https://" or anonKey = "" then
        result.error = "DRIFT licensing is not configured in this Roku build."
        m.top.result = result
        m.top.done = true
        return
    end if

    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then
        result.error = "Roku secure storage is unavailable."
        m.top.result = result
        m.top.done = true
        return
    end if

    installationId = section.Read("driftInstallationId")
    if installationId = invalid or installationId = "" then
        deviceInfo = CreateObject("roDeviceInfo")
        installationId = deviceInfo.GetRandomUUID()
        section.Write("driftInstallationId", installationId)
        section.Flush()
    end if

    session = loadDriftSession(section)
    if session = invalid then
        session = createDriftSession(baseUrl, anonKey)
    else if session.access_token = invalid or session.refresh_token = invalid then
        session = createDriftSession(baseUrl, anonKey)
    else
        refreshed = refreshDriftSession(baseUrl, anonKey, session.refresh_token)
        if refreshed <> invalid and refreshed.access_token <> invalid then
            session = refreshed
        else
            session = createDriftSession(baseUrl, anonKey)
        end if
    end if

    if session = invalid then
        result.error = "DRIFT sign-in failed. Check the network connection and Supabase Auth configuration."
        m.top.result = result
        m.top.done = true
        return
    end if
    if session.access_token = invalid or session.access_token = "" then
        result.error = "DRIFT sign-in failed. Check the network connection and Supabase Auth configuration."
        m.top.result = result
        m.top.done = true
        return
    end if
    saveDriftSession(section, session)

    deviceInfo = CreateObject("roDeviceInfo")
    devicePayload = {
        installationId: installationId
        platform: "roku"
        deviceName: deviceInfo.GetModelDisplayName()
    }
    deviceResponse = postDriftJson(baseUrl, "/functions/v1/device-register", anonKey, session.access_token, devicePayload)
    if deviceResponse = invalid then
        result.error = getDriftError(deviceResponse, "DRIFT device registration failed.")
        m.top.result = result
        m.top.done = true
        return
    end if
    if deviceResponse.device = invalid then
        result.error = getDriftError(deviceResponse, "DRIFT device registration failed.")
        m.top.result = result
        m.top.done = true
        return
    end if

    device = deviceResponse.device
    result.deviceId = device.deviceId
    result.databaseDeviceId = device.id

    if m.top.action = "pairing" then
        pairingPayload = { deviceId: device.id }
        pairingResponse = postDriftJson(baseUrl, "/functions/v1/pairing-create", anonKey, session.access_token, pairingPayload)
        if pairingResponse = invalid then
            result.error = getDriftError(pairingResponse, "Could not create the activation QR code.")
        else if pairingResponse.activationUrl = invalid then
            result.error = getDriftError(pairingResponse, "Could not create the activation QR code.")
        else
            result.activationUrl = pairingResponse.activationUrl
            result.status = "Scan the QR code with your phone. The pairing link expires in ten minutes."
        end if
    else if m.top.action = "refresh" then
        entitlementPayload = { deviceId: device.id }
        entitlementResponse = postDriftJson(baseUrl, "/functions/v1/entitlement-snapshot", anonKey, session.access_token, entitlementPayload)
        if entitlementResponse = invalid then
            result.error = getDriftError(entitlementResponse, "Licence refresh failed.")
        else if entitlementResponse.entitlement = invalid then
            result.error = getDriftError(entitlementResponse, "Licence refresh failed.")
        else if entitlementResponse.entitlement.active = true and entitlementResponse.entitlement.type = "FREE_TRIAL" then
            result.status = "Your seven-day free DRIFT Premium trial is active. No payment is taken during the trial."
        else if entitlementResponse.entitlement.active = true then
            result.status = "DRIFT Premium active — " + entitlementResponse.entitlement.type + "."
        else
            result.status = "This device is currently on the free player tier."
        end if
    else
        result.status = "DRIFT Device ID registered. It is not a hardware MAC address. This licence is permanently bound to this Roku."
    end if

    m.top.result = result
    m.top.done = true
end sub

function createDriftSession(baseUrl as String, anonKey as String) as Dynamic
    payload = { data: { app: "DRIFT" } }
    return postDriftJson(baseUrl, "/auth/v1/signup", anonKey, "", payload)
end function

function refreshDriftSession(baseUrl as String, anonKey as String, refreshToken as String) as Dynamic
    payload = { refresh_token: refreshToken }
    return postDriftJson(baseUrl, "/auth/v1/token?grant_type=refresh_token", anonKey, "", payload)
end function

function loadDriftSession(section as Object) as Dynamic
    stored = section.Read("driftAuthSessionEncrypted")
    if stored = invalid or stored = "" then return invalid

    encrypted = CreateObject("roByteArray")
    encrypted.FromBase64String(stored)
    crypto = CreateObject("roDeviceCrypto")
    if crypto = invalid then return invalid
    decrypted = crypto.Decrypt(encrypted, "device")
    if decrypted = invalid then return invalid

    session = ParseJson(decrypted.ToAsciiString())
    if session = invalid or type(session) <> "roAssociativeArray" then return invalid
    return session
end function

sub saveDriftSession(section as Object, session as Object)
    bytes = CreateObject("roByteArray")
    bytes.FromAsciiString(FormatJson(session))
    crypto = CreateObject("roDeviceCrypto")
    if crypto = invalid then return
    encrypted = crypto.Encrypt(bytes, "device")
    if encrypted = invalid then return
    section.Write("driftAuthSessionEncrypted", encrypted.ToBase64String())
    section.Flush()
end sub

function postDriftJson(baseUrl as String, path as String, anonKey as String, accessToken as String, payload as Object) as Dynamic
    transfer = CreateObject("roUrlTransfer")
    if transfer = invalid then return invalid
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()
    transfer.EnableEncodings(true)
    transfer.SetUrl(baseUrl + path)
    transfer.AddHeader("Content-Type", "application/json")
    transfer.AddHeader("apikey", anonKey)
    if accessToken <> "" then
        transfer.AddHeader("Authorization", "Bearer " + accessToken)
    end if

    responseText = transfer.PostFromString(FormatJson(payload))
    responseCode = transfer.GetResponseCode()
    if responseText = invalid or responseCode < 200 or responseCode >= 300 then
        return invalid
    end if
    return ParseJson(responseText)
end function

function getDriftError(response as Dynamic, fallback as String) as String
    if response <> invalid then
        if response.error <> invalid and response.error <> "" then return response.error
        if response.message <> invalid and response.message <> "" then return response.message
    end if
    return fallback
end function

function trimTrailingSlash(value as String) as String
    result = value
    while right(result, 1) = "/"
        result = left(result, result.len() - 1)
    end while
    return result
end function
