[CmdletBinding()]
param([Parameter(Mandatory)][string] $Path, [switch] $WizardLogoOnly)

$ErrorActionPreference = 'Stop'
$installer = New-Object -ComObject WindowsInstaller.Installer
$msi = (Resolve-Path -LiteralPath $Path).Path
$database = $installer.GetType().InvokeMember('OpenDatabase', 'InvokeMethod', $null, $installer, @($msi, 1))

function Invoke-InstallerSql([string] $Sql, [switch] $Read, [string] $StreamPath) {
    $view = $database.GetType().InvokeMember('OpenView', 'InvokeMethod', $null, $database, @($Sql))
    try {
        $arguments = @()
        if ($StreamPath) {
            $parameter = $installer.GetType().InvokeMember('CreateRecord', 'InvokeMethod', $null, $installer, @(1))
            [void]$parameter.GetType().InvokeMember('SetStream', 'InvokeMethod', $null, $parameter, @(1, $StreamPath))
            $arguments = @($parameter)
        }
        [void]$view.GetType().InvokeMember('Execute', 'InvokeMethod', $null, $view, $arguments)
        if ($Read) {
            $record = $view.GetType().InvokeMember('Fetch', 'InvokeMethod', $null, $view, @())
            if ($null -ne $record) {
                $record.GetType().InvokeMember('StringData', 'GetProperty', $null, $record, @(1))
            }
        }
    } finally {
        [void]$view.GetType().InvokeMember('Close', 'InvokeMethod', $null, $view, @())
    }
}

function Set-WizardLogo {
    $logo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../godot/assets/terminal/necrotech_icon.png')).Path
    $existingLogo = Invoke-InstallerSql 'SELECT `Name` FROM `Binary` WHERE `Name` = ''MaltonWizardLogo''' -Read
    if ($existingLogo) {
        Invoke-InstallerSql 'UPDATE `Binary` SET `Data` = ? WHERE `Name` = ''MaltonWizardLogo''' -StreamPath $logo
    } else {
        Invoke-InstallerSql 'INSERT INTO `Binary` (`Name`, `Data`) VALUES (''MaltonWizardLogo'', ?)' -StreamPath $logo
    }
    Invoke-InstallerSql 'UPDATE `Control` SET `Type` = ''Bitmap'', `X` = 18, `Y` = 56, `Width` = 104, `Height` = 104, `Attributes` = 1, `Text` = ''MaltonWizardLogo'' WHERE `Text` = ''WixUI_Bmp_Dialog'' OR `Text` = ''MaltonWizardIcon'''
    Invoke-InstallerSql 'DELETE FROM `Binary` WHERE `Name` = ''MaltonWizardIcon'''
}

if ($WizardLogoOnly) {
    Set-WizardLogo
    [void]$database.GetType().InvokeMember('Commit', 'InvokeMethod', $null, $database, @())
    return
}

$directory = Invoke-InstallerSql 'SELECT `Value` FROM `Property` WHERE `Property` = ''WIXUI_INSTALLDIR''' -Read
$browse = Invoke-InstallerSql 'SELECT `Argument` FROM `ControlEvent` WHERE `Dialog_` = ''BrowseDlg'' AND `Control_` = ''OK'' AND `Event` = ''SetTargetPath''' -Read
$next = Invoke-InstallerSql 'SELECT `Control_Next` FROM `Control` WHERE `Dialog_` = ''VerifyReadyDlg'' AND `Control` = ''Cancel''' -Read
if ($directory -ne 'INSTALLFOLDER' -or $browse -ne '[_BrowseProperty]' -or $next -notin 'Back', 'ChooseInstallFolder') {
    throw 'The Velopack MSI wizard layout changed. Check the folder picker against this version before publishing.'
}

# Per-user Velopack includes BrowseDlg, but does not link to it from the wizard.
if ($next -eq 'Back') {
    Invoke-InstallerSql 'INSERT INTO `Control` (`Dialog_`, `Control`, `Type`, `X`, `Y`, `Width`, `Height`, `Attributes`, `Text`, `Control_Next`) VALUES (''VerifyReadyDlg'', ''ChooseInstallFolder'', ''PushButton'', 25, 152, 109, 18, 2, ''Change install &folder...'', ''Back'')'
    Invoke-InstallerSql 'UPDATE `Control` SET `Control_Next` = ''ChooseInstallFolder'' WHERE `Dialog_` = ''VerifyReadyDlg'' AND `Control` = ''Cancel'''
    Invoke-InstallerSql 'INSERT INTO `ControlCondition` (`Dialog_`, `Control_`, `Action`, `Condition`) VALUES (''VerifyReadyDlg'', ''ChooseInstallFolder'', ''Show'', ''NOT Installed AND NOT VELOPACK_INSTALLDIR'')'
    Invoke-InstallerSql 'INSERT INTO `ControlEvent` (`Dialog_`, `Control_`, `Event`, `Argument`, `Condition`, `Ordering`) VALUES (''VerifyReadyDlg'', ''ChooseInstallFolder'', ''[_BrowseProperty]'', ''INSTALLFOLDER'', ''1'', 1)'
    Invoke-InstallerSql 'INSERT INTO `ControlEvent` (`Dialog_`, `Control_`, `Event`, `Argument`, `Condition`, `Ordering`) VALUES (''VerifyReadyDlg'', ''ChooseInstallFolder'', ''SpawnDialog'', ''BrowseDlg'', ''1'', 2)'
}

function Add-ShortcutOption($Feature, $Component, $Property, $Label, $Y, $NextControl) {
    $parent = Invoke-InstallerSql ('SELECT `Feature_` FROM `FeatureComponents` WHERE `Component_` = ''{0}''' -f $Component) -Read
    if ($parent -ne 'WixDefaultFeature') { throw "Unexpected shortcut component: $Component" }

    # Put each shortcut in its own feature so changes after the UI cost calculation update its action state.
    Invoke-InstallerSql ('INSERT INTO `Feature` (`Feature`, `Feature_Parent`, `Title`, `Display`, `Level`, `Attributes`) VALUES (''{0}'', ''WixDefaultFeature'', ''{1}'', 0, 1, 0)' -f $Feature, $Label)
    Invoke-InstallerSql ('DELETE FROM `FeatureComponents` WHERE `Feature_` = ''WixDefaultFeature'' AND `Component_` = ''{0}''' -f $Component)
    Invoke-InstallerSql ('INSERT INTO `FeatureComponents` (`Feature_`, `Component_`) VALUES (''{0}'', ''{1}'')' -f $Feature, $Component)
    Invoke-InstallerSql ('UPDATE `Component` SET `Condition` = ''{0} = "1"'' WHERE `Component` = ''{1}''' -f $Property, $Component)

    Invoke-InstallerSql ('INSERT INTO `Property` (`Property`, `Value`) VALUES (''{0}'', ''1'')' -f $Property)
    Invoke-InstallerSql ('INSERT INTO `CheckBox` (`Property`, `Value`) VALUES (''{0}'', ''1'')' -f $Property)
    Invoke-InstallerSql ('INSERT INTO `Control` (`Dialog_`, `Control`, `Type`, `X`, `Y`, `Width`, `Height`, `Attributes`, `Property`, `Text`, `Control_Next`) VALUES (''VerifyReadyDlg'', ''{0}'', ''CheckBox'', 25, {1}, 170, 16, 2, ''{2}'', ''{3}'', ''{4}'')' -f $Feature, $Y, $Property, $Label, $NextControl)
    Invoke-InstallerSql ('INSERT INTO `ControlCondition` (`Dialog_`, `Control_`, `Action`, `Condition`) VALUES (''VerifyReadyDlg'', ''{0}'', ''Show'', ''NOT Installed'')' -f $Feature)
    Invoke-InstallerSql ('INSERT INTO `ControlEvent` (`Dialog_`, `Control_`, `Event`, `Argument`, `Condition`, `Ordering`) VALUES (''VerifyReadyDlg'', ''{0}'', ''AddLocal'', ''{0}'', ''{1} = "1"'', 1)' -f $Feature, $Property)
    Invoke-InstallerSql ('INSERT INTO `ControlEvent` (`Dialog_`, `Control_`, `Event`, `Argument`, `Condition`, `Ordering`) VALUES (''VerifyReadyDlg'', ''{0}'', ''Remove'', ''{0}'', ''NOT {1}'', 2)' -f $Feature, $Property)
}

Add-ShortcutOption 'DesktopShortcut' 'ApplicationDesktopShortcut' 'MALTON_DESKTOP_SHORTCUT' 'Add desktop shortcut' 179 'StartMenuShortcut'
Add-ShortcutOption 'StartMenuShortcut' 'ApplicationStartMenuRootShortcut' 'MALTON_START_MENU_SHORTCUT' 'Add start menu shortcut' 198 'Back'
Invoke-InstallerSql 'UPDATE `Control` SET `Control_Next` = ''DesktopShortcut'' WHERE `Dialog_` = ''VerifyReadyDlg'' AND `Control` = ''ChooseInstallFolder'''
$secure = Invoke-InstallerSql 'SELECT `Value` FROM `Property` WHERE `Property` = ''SecureCustomProperties''' -Read
if (!$secure) { throw 'The MSI is missing its secure public property list.' }
Invoke-InstallerSql ('UPDATE `Property` SET `Value` = ''{0};MALTON_DESKTOP_SHORTCUT;MALTON_START_MENU_SHORTCUT'' WHERE `Property` = ''SecureCustomProperties''' -f $secure.Replace("'", "''"))

# Bind directly to the directory property so the display follows changes made in BrowseDlg.
Invoke-InstallerSql 'UPDATE `Control` SET `Height` = 43 WHERE `Dialog_` = ''VerifyReadyDlg'' AND `Control` = ''InstallText'''
Invoke-InstallerSql 'INSERT INTO `Control` (`Dialog_`, `Control`, `Type`, `X`, `Y`, `Width`, `Height`, `Attributes`, `Text`) VALUES (''VerifyReadyDlg'', ''InstallFolderLabel'', ''Text'', 25, 117, 320, 12, 2, ''Install folder'')'
Invoke-InstallerSql 'INSERT INTO `Control` (`Dialog_`, `Control`, `Type`, `X`, `Y`, `Width`, `Height`, `Attributes`, `Property`) VALUES (''VerifyReadyDlg'', ''CurrentInstallFolder'', ''PathEdit'', 25, 130, 320, 16, 4, ''INSTALLFOLDER'')'
Invoke-InstallerSql 'INSERT INTO `ControlCondition` (`Dialog_`, `Control_`, `Action`, `Condition`) VALUES (''VerifyReadyDlg'', ''InstallFolderLabel'', ''Show'', ''NOT Installed'')'
Invoke-InstallerSql 'INSERT INTO `ControlCondition` (`Dialog_`, `Control_`, `Action`, `Condition`) VALUES (''VerifyReadyDlg'', ''CurrentInstallFolder'', ''Show'', ''NOT Installed'')'

$icon = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../godot/assets/terminal/necrotech_icon.ico')).Path
Set-WizardLogo
Invoke-InstallerSql 'INSERT INTO `Icon` (`Name`, `Data`) VALUES (''MaltonReborn.ico'', ?)' -StreamPath $icon
Invoke-InstallerSql 'UPDATE `Shortcut` SET `Icon_` = ''MaltonReborn.ico'', `IconIndex` = 0 WHERE `Shortcut` = ''ApplicationDesktopShortcut'' OR `Shortcut` = ''ApplicationStartMenuRootShortcut'''
[void]$database.GetType().InvokeMember('Commit', 'InvokeMethod', $null, $database, @())
