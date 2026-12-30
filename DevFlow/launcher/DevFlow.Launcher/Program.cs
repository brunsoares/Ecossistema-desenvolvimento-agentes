
using System.Diagnostics;

string devFlowRoot = AppContext.BaseDirectory;
string scriptPath = Path.Combine(devFlowRoot, "devflow.ps1");

if (!File.Exists(scriptPath))
{
    Console.Error.WriteLine("Erro: devflow.ps1 não encontrado.");
    return 1;
}

var startInfo = new ProcessStartInfo
{
    FileName = "powershell.exe",
    UseShellExecute = false
};

startInfo.ArgumentList.Add("-NoProfile");
startInfo.ArgumentList.Add("-ExecutionPolicy");
startInfo.ArgumentList.Add("Bypass");
startInfo.ArgumentList.Add("-File");
startInfo.ArgumentList.Add(scriptPath);

foreach (string arg in args)
{
    startInfo.ArgumentList.Add(arg);
}

using var process = Process.Start(startInfo);

if (process == null)
{
    Console.Error.WriteLine("Não foi possível iniciar o DevFlow.");
    return 1;
}

process.WaitForExit();

return process.ExitCode;
