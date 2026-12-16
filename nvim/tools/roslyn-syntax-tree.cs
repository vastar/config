#!/usr/bin/env dotnet
#:package Microsoft.CodeAnalysis.CSharp@5.13.0
#:property PublishAot=false
#:property PublishTrimmed=false

using System.Text;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp;
using Microsoft.CodeAnalysis.Text;

var target = args.Length > 0 ? args[0] : "--stdin";
string source;
string path = "";

if (target == "--stdin")
{
    source = Console.In.ReadToEnd();
}
else
{
    path = Path.GetFullPath(target);
    if (!File.Exists(path))
    {
        Console.Error.WriteLine($"file not found: {path}");
        return 2;
    }
    source = File.ReadAllText(path);
}

var text = SourceText.From(source, Encoding.UTF8);
var parseOptions = CSharpParseOptions.Default.WithLanguageVersion(LanguageVersion.Preview);
var tree = CSharpSyntaxTree.ParseText(text, parseOptions, path: path);
var root = tree.GetRoot();

if (path.Length > 0)
{
    Console.WriteLine($"# {path}");
}
PrintNode(root, 0, text);
return 0;

static void PrintNode(SyntaxNode node, int indent, SourceText text)
{
    var (sl, sc) = Position(text, node.SpanStart);
    var (el, ec) = Position(text, node.Span.End);
    Console.WriteLine($"{Indent(indent)}{node.Kind()} [{sl}:{sc} - {el}:{ec}]");

    foreach (var child in node.ChildNodesAndTokens())
    {
        if (child.IsNode)
        {
            PrintNode(child.AsNode()!, indent + 1, text);
        }
        else
        {
            var token = child.AsToken();
            var (tl, tc) = Position(text, token.SpanStart);
            var (tle, tce) = Position(text, token.Span.End);
            var value = token.IsMissing ? "<missing>" : Escape(token.Text);
            Console.WriteLine($"{Indent(indent + 1)}{token.Kind()} [{tl}:{tc} - {tle}:{tce}] {value}");
        }
    }
}

static (int Line, int Column) Position(SourceText text, int position)
{
    var line = text.Lines.GetLinePosition(position);
    return (line.Line + 1, line.Character + 1);
}

static string Indent(int level) => new(' ', level * 2);

static string Escape(string value)
{
    if (value.Length > 60)
    {
        value = value[..60] + "...";
    }
    return "\"" + value
        .Replace("\\", "\\\\")
        .Replace("\"", "\\\"")
        .Replace("\r", "\\r")
        .Replace("\n", "\\n")
        .Replace("\t", "\\t") + "\"";
}
