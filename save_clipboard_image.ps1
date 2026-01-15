# Clipboard Image Sync for Windows-WSL
# Saves Windows clipboard image to a file for WSL to access

param(
    [string]$OutputPath = "$env:TEMP\wsl_clipboard_image.png",
    [switch]$GetHash
)

Add-Type -AssemblyName System.Windows.Forms

try {
    $image = [System.Windows.Forms.Clipboard]::GetImage()
    
    if ($null -eq $image) {
        if ($GetHash) {
            Write-Output "NO_IMAGE"
        }
        exit 1
    }
    
    if ($GetHash) {
        # Fast hash: use image dimensions + timestamp as change indicator
        # This is much faster than computing actual image hash
        $ms = New-Object System.IO.MemoryStream
        $image.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $bytes = $ms.ToArray()
        $ms.Close()
        
        # Use MD5 for speed (not security)
        $md5 = [System.Security.Cryptography.MD5]::Create()
        $hashBytes = $md5.ComputeHash($bytes)
        $hash = [BitConverter]::ToString($hashBytes) -replace '-', ''
        Write-Output $hash
        
        $image.Dispose()
        exit 0
    }
    
    # Save actual image
    $image.Save($OutputPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $image.Dispose()
    
    Write-Output $OutputPath
    exit 0
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
