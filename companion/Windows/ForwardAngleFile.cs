using System.Globalization;

namespace TartarusStickAngle;

internal sealed class ForwardAngleFile(string path)
{
    public decimal? Read()
    {
        try
        {
            using var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
            using var reader = new StreamReader(stream);
            Span<char> text = stackalloc char[65];
            int count = reader.ReadBlock(text);
            if (count == text.Length || !decimal.TryParse(text[..count], NumberStyles.Float, CultureInfo.InvariantCulture, out var value))
                throw new InvalidDataException("The saved forward angle is invalid.");
            return Math.Clamp(value, -180m, 180m);
        }
        catch (FileNotFoundException) { return null; }
        catch (DirectoryNotFoundException) { return null; }
    }

    public void Save(decimal value)
    {
        string directory = Path.GetDirectoryName(path)!;
        Directory.CreateDirectory(directory);
        string temporary = Path.Combine(directory, Path.GetRandomFileName());
        var stream = new FileStream(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None);
        try
        {
            using (stream)
            using (var writer = new StreamWriter(stream))
                writer.Write(value.ToString("0.0", CultureInfo.InvariantCulture));
            File.Move(temporary, path, true);
        }
        finally { File.Delete(temporary); }
    }
}
