# The DACL of a file as the real icacls saves it, so that the entries are
# compared by SID, whatever the display language and account names are. Windows
# only.
function Get-FileAcl {
  param([Parameter(Mandatory)][string]$Path)

  $saved = Join-Path $TestDrive 'acl.txt'
  & icacls $Path /save $saved | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "icacls /save failed: $LASTEXITCODE" }
  # The first line is the file name, the second its SDDL.
  $sddl = @(Get-Content -LiteralPath $saved -Encoding Unicode)[1]
  $descriptor = New-Object System.Security.AccessControl.RawSecurityDescriptor $sddl
  [pscustomobject]@{
    Protected = [bool] ($descriptor.ControlFlags -band
      [System.Security.AccessControl.ControlFlags]::DiscretionaryAclProtected)
    Entries   = @($descriptor.DiscretionaryAcl | ForEach-Object {
        [pscustomobject]@{
          Sid       = $_.SecurityIdentifier.Value
          Qualifier = "$($_.AceQualifier)"
          Mask      = $_.AccessMask
          Inherited = $_.IsInherited
        }
      })
  }
}

# Asserts that the file holds one entry: the current user's (R,W).
function Test-UserOnlyAcl {
  param([Parameter(Mandatory)][string]$Path)

  $acl = Get-FileAcl -Path $Path
  $acl.Protected | Should -BeTrue
  $acl.Entries.Count | Should -Be 1
  $acl.Entries[0].Sid |
    Should -BeExactly ([System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
  $acl.Entries[0].Qualifier | Should -BeExactly 'AccessAllowed'
  # FILE_GENERIC_READ and FILE_GENERIC_WRITE, which icacls shows as (R,W).
  $acl.Entries[0].Mask | Should -Be 0x12019F
  $acl.Entries[0].Inherited | Should -BeFalse
}

# Asserts that the path is protected and holds exactly the expected allow
# entries, given as SID = access mask.
function Test-FileAclEntry {
  param(
    [Parameter(Mandatory)][string]$Path,
    [Parameter(Mandatory)][hashtable]$Expected
  )

  $acl = Get-FileAcl -Path $Path
  $acl.Protected | Should -BeTrue
  $actual = @($acl.Entries | ForEach-Object {
      "$($_.Qualifier) $($_.Sid) 0x$($_.Mask.ToString('X')) inherited=$($_.Inherited)"
    } | Sort-Object)
  $wanted = @($Expected.GetEnumerator() | ForEach-Object {
      "AccessAllowed $($_.Key) 0x$($_.Value.ToString('X')) inherited=False"
    } | Sort-Object)
  $actual -join [Environment]::NewLine |
    Should -BeExactly ($wanted -join [Environment]::NewLine)
}
