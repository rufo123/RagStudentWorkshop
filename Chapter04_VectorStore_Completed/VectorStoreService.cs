using Microsoft.Extensions.AI;
using OllamaSharp;
using Qdrant.Client;
using Qdrant.Client.Grpc;

namespace Chapter04_VectorStore_Completed;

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
