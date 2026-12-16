#!/usr/bin/env dotnet
#:package Microsoft.CodeAnalysis.CSharp.Workspaces@5.13.0
#:package Microsoft.CodeAnalysis.Workspaces.MSBuild@5.13.0
#:property PublishAot=false
#:property PublishTrimmed=false
#:property JsonSerializerIsReflectionEnabledByDefault=true

using System.Text.Encodings.Web;
using System.Text.Json;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.MSBuild;

if (args.Length < 1)
{
    Console.Error.WriteLine("usage: roslyn-source-gen <project.csproj | solution.sln | solution.slnx>");
    return 2;
}

var target = Path.GetFullPath(args[0]);
if (!File.Exists(target))
{
    Console.Error.WriteLine($"target not found: {target}");
    return 2;
}

var warnings = new List<string>();
try
{
    using var workspace = MSBuildWorkspace.Create(new Dictionary<string, string>
    {
        ["BuildingInsideVisualStudio"] = "true",
        ["RunAnalyzers"] = "false",
        ["RunAnalyzersDuringBuild"] = "false",
        ["EnforceCodeStyleInBuild"] = "false",
        ["GenerateDocumentationFile"] = "false",
        ["GenerateSerializationAssembly"] = "false",
    });
    workspace.RegisterWorkspaceFailedHandler(e =>
    {
        if (e.Diagnostic.Kind == WorkspaceDiagnosticKind.Failure)
        {
            lock (warnings)
            {
                warnings.Add(e.Diagnostic.Message);
            }
        }
    });

    var isSolution = target.EndsWith(".sln", StringComparison.OrdinalIgnoreCase)
        || target.EndsWith(".slnx", StringComparison.OrdinalIgnoreCase);
    if (isSolution)
    {
        await workspace.OpenSolutionAsync(target);
    }
    else
    {
        await workspace.OpenProjectAsync(target);
    }

    var documents = new List<(string Project, string Generator, string HintName, string Text)>();
    foreach (var project in workspace.CurrentSolution.Projects
        .OrderBy(p => p.Name, StringComparer.OrdinalIgnoreCase))
    {
        var generated = await project.GetSourceGeneratedDocumentsAsync();
        foreach (var document in generated
            .OrderBy(d => DescribeGenerator(d), StringComparer.OrdinalIgnoreCase)
            .ThenBy(d => d.HintName, StringComparer.OrdinalIgnoreCase))
        {
            var text = await document.GetTextAsync();
            documents.Add((
                project.Name,
                DescribeGenerator(document),
                document.HintName,
                text.ToString()));
        }
    }

    using var stdout = Console.OpenStandardOutput();
    using var writer = new Utf8JsonWriter(stdout, new JsonWriterOptions
    {
        Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping,
    });
    writer.WriteStartObject();
    writer.WriteString("target", target);
    writer.WriteStartArray("documents");
    foreach (var document in documents)
    {
        writer.WriteStartObject();
        writer.WriteString("project", document.Project);
        writer.WriteString("generator", document.Generator);
        writer.WriteString("hintName", document.HintName);
        writer.WriteString("text", document.Text);
        writer.WriteEndObject();
    }
    writer.WriteEndArray();
    writer.WriteStartArray("warnings");
    foreach (var warning in warnings)
    {
        writer.WriteStringValue(warning);
    }
    writer.WriteEndArray();
    writer.WriteEndObject();
    writer.Flush();
    Console.Out.WriteLine();
    return 0;
}
catch (Exception ex)
{
    Console.Error.WriteLine(ex.Message);
    return 1;
}

static string DescribeGenerator(SourceGeneratedDocument document)
{
    var filePath = document.FilePath;
    if (!string.IsNullOrEmpty(filePath))
    {
        var typeDir = Path.GetDirectoryName(filePath);
        var assemblyDir = typeDir is null ? null : Path.GetDirectoryName(typeDir);
        var typeName = typeDir is null ? null : Path.GetFileName(typeDir);
        var assemblyName = assemblyDir is null ? null : Path.GetFileName(assemblyDir);
        if (!string.IsNullOrEmpty(assemblyName) && !string.IsNullOrEmpty(typeName))
        {
            return $"{assemblyName}/{typeName}";
        }
    }

    return "unknown";
}
