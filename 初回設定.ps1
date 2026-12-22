# Work Diary 起動用ファイル(最初の設定と、ツールを更新したときだけ使います)
#
# すること
#   1. このパソコンの中だけで使えるアドレス http://localhost:47831/ を用意する
#   2. いつものブラウザで Work Diary を開く
#   3. 2分たったら自動で終わる(途中でこの画面を閉じてもかまいません)
# しないこと
#   - インターネットや社内ネットワークとの通信(ほかのパソコンからは接続できません)
#   - 下の2つ以外のファイルの読み取り。JSON(勤怠・交通費のデータ)は渡しません
#   - 設定の変更、インストール、管理者権限の使用

$port  = 47831
$files = @{
    '/work-diary.html' = 'text/html; charset=utf-8'
    '/sw.js'           = 'text/javascript; charset=utf-8'
}

# 127.0.0.1 (このパソコン自身)からの接続だけを受け付ける
$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $port)
try { $listener.Start() }
catch {
    Write-Host "開始できませんでした: $($_.Exception.Message)"
    Read-Host 'Enter キーで閉じます'
    exit 1
}

Write-Host 'ブラウザで Work Diary を開きます。画面の下に「準備ができました」と出たら、この画面は閉じて大丈夫です。'
Start-Process "http://localhost:$port/work-diary.html?update"

$end = (Get-Date).AddMinutes(2)
while ((Get-Date) -lt $end) {
    if (-not $listener.Pending()) { Start-Sleep -Milliseconds 50; continue }
    $client = $listener.AcceptTcpClient()
    try {
        $client.ReceiveTimeout = 2000
        $stream = $client.GetStream()

        # 要求されたファイル名を読み取る(1行目だけ使い、残りは読み飛ばす)
        $reader = New-Object System.IO.StreamReader($stream)
        $path = (($reader.ReadLine() -split ' ')[1] -split '\?')[0]
        while ($reader.ReadLine()) { }

        # 上の一覧にある2つだけを返し、それ以外は「ありません」と返す
        if ($files.ContainsKey($path)) {
            $status = '200 OK'; $type = $files[$path]
            $body = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot $path.Substring(1)))
        } else {
            $status = '404 Not Found'; $type = 'text/plain'; $body = [byte[]]@()
        }
        $head = "HTTP/1.1 $status`r`nContent-Type: $type`r`nContent-Length: $($body.Length)`r`n" +
                "Cache-Control: no-store`r`nConnection: close`r`n`r`n"
        $headBytes = [System.Text.Encoding]::ASCII.GetBytes($head)
        $stream.Write($headBytes, 0, $headBytes.Length)
        $stream.Write($body, 0, $body.Length)
    }
    catch { }   # 途中で切れた接続は無視して続ける
    finally { $client.Close() }
}
$listener.Stop()
