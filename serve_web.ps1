$port = 8080
$webRoot = Join-Path $PSScriptRoot "build\web"

if (-not (Test-Path $webRoot)) {
    Write-Error "Web root not found: $webRoot"
    exit 1
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")
$listener.Prefixes.Add("http://127.0.0.1:$port/")

try {
    $listener.Start()
    Write-Host "HiTech Web Server running at http://localhost:$port/"
} catch {
    Write-Error "Failed to start HttpListener on port ${port}: $_"
    exit 1
}

$mimeTypes = @{
    ".html" = "text/html; charset=utf-8"
    ".js"   = "application/javascript; charset=utf-8"
    ".json" = "application/json; charset=utf-8"
    ".css"  = "text/css; charset=utf-8"
    ".wasm" = "application/wasm"
    ".png"  = "image/png"
    ".jpg"  = "image/jpeg"
    ".jpeg" = "image/jpeg"
    ".ico"  = "image/x-icon"
    ".otf"  = "font/otf"
    ".ttf"  = "font/ttf"
    ".svg"  = "image/svg+xml"
}

while ($listener.IsListening) {
    try {
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response

        $localPath = $request.Url.LocalPath
        if ($localPath -eq "/api/generate-image") {
            $response.AddHeader("Access-Control-Allow-Origin", "*")
            $response.AddHeader("Access-Control-Allow-Methods", "GET, OPTIONS")
            $response.AddHeader("Access-Control-Allow-Headers", "*")

            if ($request.HttpMethod -eq "OPTIONS") {
                $response.StatusCode = 200
                $response.Close()
                continue
            }

            $prompt = $request.QueryString["prompt"]
            if ([string]::IsNullOrWhiteSpace($prompt)) {
                $response.StatusCode = 400
                $response.Close()
                continue
            }

            $model = $request.QueryString["model"]
            if ([string]::IsNullOrWhiteSpace($model)) { $model = "flux" }
            $width = $request.QueryString["width"]
            if ([string]::IsNullOrWhiteSpace($width)) { $width = "512" }
            $height = $request.QueryString["height"]
            if ([string]::IsNullOrWhiteSpace($height)) { $height = "512" }
            $seed = $request.QueryString["seed"]
            if ([string]::IsNullOrWhiteSpace($seed)) { $seed = "12345" }

            try {
                $encodedPrompt = [System.Uri]::EscapeDataString($prompt)
                $targetUrl = "https://image.pollinations.ai/prompt/${encodedPrompt}?model=${model}&width=${width}&height=${height}&nologo=true&seed=${seed}"
                
                $wc = New-Object System.Net.WebClient
                $wc.Headers.Add("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36")
                $imageBytes = $wc.DownloadData($targetUrl)

                if ($imageBytes -and $imageBytes.Length -gt 1500) {
                    $response.ContentType = "image/jpeg"
                    $response.ContentLength64 = $imageBytes.Length
                    $response.OutputStream.Write($imageBytes, 0, $imageBytes.Length)
                } else {
                    $response.StatusCode = 502
                }
            } catch {
                $response.StatusCode = 500
            }
            $response.Close()
            continue
        }

        $urlPath = $request.Url.LocalPath.TrimStart('/')
        if ([string]::IsNullOrWhiteSpace($urlPath)) {
            $urlPath = "index.html"
        }

        $filePath = Join-Path $webRoot $urlPath

        # Support clean URLs / routing fallback to index.html for SPA
        if (-not (Test-Path $filePath) -or (Test-Path $filePath -PathType Container)) {
            $filePath = Join-Path $webRoot "index.html"
        }

        if (Test-Path $filePath -PathType Leaf) {
            $ext = [System.IO.Path]::GetExtension($filePath).ToLower()
            $contentType = $mimeTypes[$ext]
            if (-not $contentType) {
                $contentType = "application/octet-stream"
            }

            $response.ContentType = $contentType
            $bytes = [System.IO.File]::ReadAllBytes($filePath)
            $response.ContentLength64 = $bytes.Length
            $response.AddHeader("Access-Control-Allow-Origin", "*")
            $response.AddHeader("Cross-Origin-Opener-Policy", "same-origin")
            $response.AddHeader("Cross-Origin-Embedder-Policy", "credentialless")
            $response.AddHeader("Cache-Control", "no-cache, no-store, must-revalidate")
            $response.AddHeader("Pragma", "no-cache")
            $response.AddHeader("Expires", "0")
            if ($request.HttpMethod -ne "HEAD") {
                $response.OutputStream.Write($bytes, 0, $bytes.Length)
            }
        } else {
            $response.StatusCode = 404
        }
        $response.Close()
    } catch {
        # ignore client disconnects
    }
}
