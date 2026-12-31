
using System.Diagnostics;
using System.Reflection;

string devFlowRoot = AppContext.BaseDirectory;
string runtimeRoot = Path.Combine(devFlowRoot, ".runtime");

try
{
    ExtractEmbeddedFiles(runtimeRoot);

    string scriptPath = Path.Combine(runtimeRoot, "devflow.ps1");

    if (!File.Exists(scriptPath))
    {
        Console.Error.WriteLine("Erro: devflow.ps1 não encontrado.");
        return 1;
    }

    var startInfo = new ProcessStartInfo
    {
        FileName = "powershell.exe",
        WorkingDirectory = runtimeRoot,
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
}
catch (Exception ex)
{
    Console.Error.WriteLine($"Erro ao iniciar o DevFlow: {ex.Message}");
    return 1;
}

static void ExtractEmbeddedFiles(string destination)
{
    Assembly assembly = Assembly.GetExecutingAssembly();

    Directory.CreateDirectory(destination);

    foreach (string resourceName in assembly.GetManifestResourceNames())
    {
        string relativePath;

        if (resourceName == "devflow.ps1")
        {
            relativePath = "devflow.ps1";
        }
        else if (resourceName.StartsWith("src/") ||
                 resourceName.StartsWith("scripts/"))
        {
            relativePath = resourceName.Replace('/', Path.DirectorySeparatorChar);
        }
        else
        {
            continue;
        }

        string filePath = Path.Combine(destination, relativePath);

        Directory.CreateDirectory(Path.GetDirectoryName(filePath)!);

        using Stream resource = assembly.GetManifestResourceStream(resourceName)
            ?? throw new InvalidOperationException(
                $"Recurso não encontrado: {resourceName}");

        using FileStream file = File.Create(filePath);

        resource.CopyTo(file);
    }
}
