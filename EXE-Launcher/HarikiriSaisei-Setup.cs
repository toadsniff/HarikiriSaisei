// Harikiri Saisei - ROM-free GUI entry point for existing PowerShell installer.
// Does not include ROMs, generated game binaries, or build tools.
using System;
using System.IO;
using System.Diagnostics;
using System.Windows.Forms;
using System.Text;

internal static class SetupEntry {
    [STAThread]
    private static int Main() {
        Application.EnableVisualStyles();
        try {
            string root = AppDomain.CurrentDomain.BaseDirectory;
            string script = Path.Combine(root, "Installer", "Install-HarikiriSaisei.ps1");
            string catalog = Path.Combine(root, "Installer", "games.json");
            string builder = Path.Combine(root, "Installer", "Build-PortableLauncher.ps1");
            if (!File.Exists(script) || !File.Exists(catalog) || !File.Exists(builder)) {
                MessageBox.Show("The installer files are incomplete. Extract the entire release ZIP, then run HarikiriSaisei-Setup.exe from the extracted folder.\n\nExpected: Installer\\Install-HarikiriSaisei.ps1, games.json, and Build-PortableLauncher.ps1.",
                    "Harikiri Saisei - Missing files", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 2;
            }
            // The installer requires Windows PowerShell 5.1 and a separate native toolchain.
            string shell = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows),
                @"System32\WindowsPowerShell\v1.0\powershell.exe");
            if (!File.Exists(shell)) {
                MessageBox.Show("Windows PowerShell 5.1 is unavailable on this system.",
                    "Harikiri Saisei", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return 3;
            }
            var start = new ProcessStartInfo(shell);
            start.Arguments = "-NoLogo -NoProfile -STA -File \"" + script.Replace("\"", "\\\"") + "\"";
            start.WorkingDirectory = root;
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            start.WindowStyle = ProcessWindowStyle.Hidden;
            // No privilege escalation and no execution-policy bypass.
            using (Process process = Process.Start(start)) {
                if (process == null) throw new InvalidOperationException("Could not start the installer.");
                process.WaitForExit();
                if (process.ExitCode != 0) {
                    MessageBox.Show("The installer exited with code " + process.ExitCode + ". Review the installer logs before retrying.",
                        "Harikiri Saisei - Installer stopped", MessageBoxButtons.OK, MessageBoxIcon.Warning);
                }
                return process.ExitCode;
            }
        } catch (Exception ex) {
            MessageBox.Show(ex.Message, "Harikiri Saisei - Setup error", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
