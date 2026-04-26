# Chapter 4 — Vector Store with Qdrant

In this chapter you will store text embeddings in **Qdrant** — a vector database — and search for similar documents.

> ℹ️ **Catch-up:** If you didn't finish earlier chapters, no worries — just make sure the prerequisites are installed before continuing.

---

## What is a vector database?

In Chapter 3 we turned text into vectors and compared them manually.
But what if you have thousands of documents? You can't compare all of them one by one!

A **vector database** stores vectors and lets you search for the most similar ones very quickly.
**Qdrant** is a popular open-source vector database that we have running in K2s.

---

## 4.1 Look at the project

This project includes:
- `Program.cs` — the file you will edit

New NuGet package in this chapter:
- `Qdrant.Client` — the official .NET client for Qdrant

---

## 4.2 Create the VectorStoreService class

**Create a new file** called `VectorStoreService.cs` in the project folder.

### Step A — Define the class and constructor

```csharp
using Microsoft.Extensions.AI;
using OllamaSharp;
using Qdrant.Client;
using Qdrant.Client.Grpc;

namespace Chapter04_VectorStore;

public class VectorStoreService
{
    private readonly IEmbeddingGenerator<string, Embedding<float>> _embeddingGenerator;
    private readonly QdrantClient _qdrantClient;

    public VectorStoreService()
    {
        // Embedding generator (bge-m3 produces 1024-dimensional vectors)
        _embeddingGenerator = new OllamaApiClient("http://localhost:11434", "bge-m3");

        // Qdrant client (connects to Qdrant running in K2s)
        _qdrantClient = new QdrantClient("localhost", 6334);
    }
}
```

### Step B — Add the RunAsync method to create a collection and store documents

```csharp
public async Task RunAsync()
{
    const string collectionName = "workshop_docs";
    const int vectorSize = 1024; // bge-m3 produces 1024-dimensional vectors

    // Delete collection if it already exists (for a clean start)
    try
    {
        await _qdrantClient.DeleteCollectionAsync(collectionName);
    }
    catch
    {
        // Collection might not exist yet — that's fine
    }

    // Create the collection
    await _qdrantClient.CreateCollectionAsync(collectionName, new VectorParams
    {
        Size = vectorSize,
        Distance = Distance.Cosine
    });

    Console.WriteLine($"Created collection '{collectionName}'\n");

    var documents = new List<string>
    {
        "Flamorax is a Fire-type Pokémon that evolves from Cinderpup at level 16.",
        "Glaciveil is an Ice/Fairy-type Pokémon known for its crystalline veil.",
        "Thornbeak is a Grass/Flying-type Pokémon found in deep forests.",
        "Voltorion is an Electric-type Pokémon that generates thunderstorms when angry.",
        "Abyssmaw is a Water/Dark-type Pokémon that lurks in underwater caverns.",
        "Blazethorn is a Fire/Grass-type Pokémon with thorny, flame-tipped vines."
    };

    Console.WriteLine("Generating embeddings and storing in Qdrant...\n");

    // Generate embeddings for all documents
    var embeddings = await _embeddingGenerator.GenerateAsync(documents);

    // Build Qdrant points (each point = ID + vector + payload with the original text)
    var points = new List<PointStruct>();
    for (int i = 0; i < documents.Count; i++)
    {
        var point = new PointStruct
        {
            Id = (ulong)i,
            Vectors = embeddings[i].Vector.ToArray(),
            Payload =
            {
                ["text"] = documents[i]
            }
        };
        points.Add(point);
    }

    // Upsert all points into the collection
    await _qdrantClient.UpsertAsync(collectionName, points);
    Console.WriteLine($"Stored {documents.Count} documents in Qdrant.\n");

    // Now let's search! Embed a query and find the most similar documents.
    var query = "Which Pokémon uses fire attacks?";
    Console.WriteLine($"Query: \"{query}\"\n");

    var queryEmbedding = await _embeddingGenerator.GenerateAsync(query);
    var queryVector = queryEmbedding.Vector.ToArray();

    // Search for the top 3 most similar documents
    var searchResults = await _qdrantClient.SearchAsync(
        collectionName,
        queryVector,
        limit: 3
    );

    Console.WriteLine("Top 3 results:");
    foreach (var result in searchResults)
    {
        var text = result.Payload["text"].StringValue;
        Console.WriteLine($"  Score: {result.Score:F4} — \"{text}\"");
    }

    Console.WriteLine("\nDone!");
}
```

---

### Full VectorStoreService.cs

```csharp
using Microsoft.Extensions.AI;
using OllamaSharp;
using Qdrant.Client;
using Qdrant.Client.Grpc;

namespace Chapter04_VectorStore;

public class VectorStoreService
{
    private readonly IEmbeddingGenerator<string, Embedding<float>> _embeddingGenerator;
    private readonly QdrantClient _qdrantClient;

    public VectorStoreService()
    {
        _embeddingGenerator = new OllamaApiClient("http://localhost:11434", "bge-m3");
        _qdrantClient = new QdrantClient("localhost", 6334);
    }

    public async Task RunAsync()
    {
        const string collectionName = "workshop_docs";
        const int vectorSize = 1024;

        try
        {
            await _qdrantClient.DeleteCollectionAsync(collectionName);
        }
        catch
        {
            // Collection might not exist yet
        }

        await _qdrantClient.CreateCollectionAsync(collectionName, new VectorParams
        {
            Size = vectorSize,
            Distance = Distance.Cosine
        });

        Console.WriteLine($"Created collection '{collectionName}'\n");

        var documents = new List<string>
        {
            "Flamorax is a Fire-type Pokémon that evolves from Cinderpup at level 16.",
            "Glaciveil is an Ice/Fairy-type Pokémon known for its crystalline veil.",
            "Thornbeak is a Grass/Flying-type Pokémon found in deep forests.",
            "Voltorion is an Electric-type Pokémon that generates thunderstorms when angry.",
            "Abyssmaw is a Water/Dark-type Pokémon that lurks in underwater caverns.",
            "Blazethorn is a Fire/Grass-type Pokémon with thorny, flame-tipped vines."
        };

        Console.WriteLine("Generating embeddings and storing in Qdrant...\n");

        var embeddings = await _embeddingGenerator.GenerateAsync(documents);

        var points = new List<PointStruct>();
        for (int i = 0; i < documents.Count; i++)
        {
            points.Add(new PointStruct
            {
                Id = (ulong)i,
                Vectors = embeddings[i].Vector.ToArray(),
                Payload = { ["text"] = documents[i] }
            });
        }

        await _qdrantClient.UpsertAsync(collectionName, points);
        Console.WriteLine($"Stored {documents.Count} documents in Qdrant.\n");

        var query = "Which Pokémon uses fire attacks?";
        Console.WriteLine($"Query: \"{query}\"\n");

        var queryEmbedding = await _embeddingGenerator.GenerateAsync(query);
        var queryVector = queryEmbedding.Vector.ToArray();

        var searchResults = await _qdrantClient.SearchAsync(
            collectionName,
            queryVector,
            limit: 3
        );

        Console.WriteLine("Top 3 results:");
        foreach (var result in searchResults)
        {
            var text = result.Payload["text"].StringValue;
            Console.WriteLine($"  Score: {result.Score:F4} — \"{text}\"");
        }

        Console.WriteLine("\nDone!");
    }
}
```

---

## 4.3 Update Program.cs

```csharp
using Chapter04_VectorStore;

var vectorStoreService = new VectorStoreService();
await vectorStoreService.RunAsync();
```

---

## 4.4 Run it

Make sure Qdrant is running (check `http://localhost:6333/dashboard`), then:

```bash
dotnet run
```

You should see the query results ranked by similarity score! The documents about Flamorax and Blazethorn should be at the top. 🎉

---

## 4.5 Experiment (optional)

- Try different queries like "Which Pokémon lives in water?" and see which documents come back
- Add more Pokémon entries to the list and re-run
- Change `limit` to return more or fewer results
- Open the Qdrant dashboard and browse the collection

---

## ✅ Chapter complete!

You now know how to store and search vectors in a real vector database.
In the final chapter we will bring everything together into a complete **RAG pipeline**!

👉 Continue to **Chapter 5 — Full RAG Pipeline**
