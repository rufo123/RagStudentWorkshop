using Microsoft.Extensions.AI;
using OllamaSharp;

namespace Chapter03_Embeddings_Completed;

public class EmbeddingService
{
    private readonly IEmbeddingGenerator<string, Embedding<float>> _embeddingGenerator;

    public EmbeddingService()
    {
        _embeddingGenerator = new OllamaApiClient("http://localhost:11434", "bge-m3");
    }

    public async Task RunAsync()
    {
        var texts = new List<string>
        {
            "Flamorax breathes scorching fireballs at its opponents.",
            "Blazethorn shoots burning embers from its tail.",
            "Glaciveil floats silently over frozen lakes at dawn.",
            "Thornbeak pecks at berry trees deep in the forest."
        };

        Console.WriteLine("Generating embeddings for sample texts...\n");

        var embeddings = await _embeddingGenerator.GenerateAsync(texts);

        for (int i = 0; i < texts.Count; i++)
        {
            var vector = embeddings[i].Vector;
            Console.WriteLine($"Text: \"{texts[i]}\"");
            Console.WriteLine($"  Vector length: {vector.Length}");
            Console.WriteLine($"  First 5 values: [{string.Join(", ", vector.ToArray().Take(5).Select(v => v.ToString("F4")))}]");
            Console.WriteLine();
        }

        Console.WriteLine("=== Similarity Comparison ===\n");

        for (int i = 1; i < texts.Count; i++)
        {
            float similarity = CosineSimilarity(embeddings[0].Vector, embeddings[i].Vector);
            Console.WriteLine($"Similarity(\"{texts[0]}\", \"{texts[i]}\") = {similarity:F4}");
        }

        Console.WriteLine("\nDone!");
    }

    private static float CosineSimilarity(ReadOnlyMemory<float> a, ReadOnlyMemory<float> b)
    {
        var spanA = a.Span;
        var spanB = b.Span;
        float dot = 0, magA = 0, magB = 0;
        for (int i = 0; i < spanA.Length; i++)
        {
            dot += spanA[i] * spanB[i];
            magA += spanA[i] * spanA[i];
            magB += spanB[i] * spanB[i];
        }
        return dot / (MathF.Sqrt(magA) * MathF.Sqrt(magB));
    }
}
