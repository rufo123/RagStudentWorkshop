# Chapter 3 — Text Embeddings

In this chapter you will learn how to turn text into **vectors** (arrays of numbers) using the `bge-m3` embedding model.

> ℹ️ **Catch-up:** If you didn't finish Chapter 2, no worries — just make sure the prerequisites are installed before continuing.

---

## What are embeddings?

An **embedding** is a way to represent text as a list of numbers (a vector).
Similar texts produce similar vectors. This lets us **search** for related content — which is the key idea behind RAG.

For example:
- "Flamorax breathes scorching fireballs" → `[0.12, -0.34, 0.56, ...]` (1024 numbers)
- "Blazethorn shoots burning embers" → `[0.11, -0.33, 0.55, ...]` (very similar!)
- "Glaciveil floats silently over frozen lakes" → `[-0.87, 0.42, -0.11, ...]` (very different)

---

## 3.1 Look at the project

This project already has:
- `Program.cs` — the file you will edit

---

## 3.2 Create the EmbeddingService class

**Create a new file** called `EmbeddingService.cs` in the project folder.

### Step A — Define the class and constructor

```csharp
using Microsoft.Extensions.AI;
using OllamaSharp;

namespace Chapter03_Embeddings;

public class EmbeddingService
{
    private readonly IEmbeddingGenerator<string, Embedding<float>> _embeddingGenerator;

    public EmbeddingService()
    {
        // OllamaApiClient directly implements IEmbeddingGenerator
        // Pass the model name (bge-m3) in the constructor
        _embeddingGenerator = new OllamaApiClient("http://localhost:11434", "bge-m3");
    }
}
```

### Step B — Add the RunAsync method to generate embeddings

```csharp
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

    // Compare first text with all others
    for (int i = 1; i < texts.Count; i++)
    {
        float similarity = CosineSimilarity(embeddings[0].Vector, embeddings[i].Vector);
        Console.WriteLine($"Similarity(\"{texts[0]}\", \"{texts[i]}\") = {similarity:F4}");
    }

    Console.WriteLine("\nDone!");
}
```

### Step C — Add the cosine similarity helper method

```csharp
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
```

---

### Full EmbeddingService.cs

```csharp
using Microsoft.Extensions.AI;
using OllamaSharp;

namespace Chapter03_Embeddings;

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
```

---

## 3.3 Update Program.cs

```csharp
using Chapter03_Embeddings;

var embeddingService = new EmbeddingService();
await embeddingService.RunAsync();
```

---

## 3.4 Run it

```bash
dotnet run
```

You should see the vector lengths, first few values, and similarity scores.
Notice how "Flamorax breathes fireballs" is most similar to "Blazethorn shoots embers"! 🎉

---

## 3.5 Experiment (optional)

- Add your own made-up Pokémon descriptions and see how similar they are
- What happens if you embed the same text twice? Are the vectors identical?
- Try embedding Pokémon descriptions in a different language — does `bge-m3` handle it? (Hint: yes, it's multilingual!)

---

## ✅ Chapter complete!

You now understand how text embeddings work and how to generate them.
In the next chapter we will store these vectors in **Qdrant** — a vector database — so we can search through lots of documents quickly.

👉 Continue to **Chapter 4 — Vector Store**
