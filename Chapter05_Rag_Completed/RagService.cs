using Microsoft.Extensions.AI;
using OllamaSharp;
using Qdrant.Client;
using Qdrant.Client.Grpc;

namespace Chapter05_Rag_Completed;

public class RagService
{
    private readonly IChatClient _chatClient;
    private readonly IEmbeddingGenerator<string, Embedding<float>> _embeddingGenerator;
    private readonly QdrantClient _qdrantClient;

    private readonly List<string> _knowledgeBase = new()
    {
        "Flamorax is a Fire-type Pokemon that evolves from Cinderpup at level 16.",
        "Glaciveil is an Ice/Fairy-type Pokemon known for creating blizzards with its crystalline veil.",
        "Thornbeak is a Grass/Flying-type Pokemon that nests in the tallest trees of Verdalon Forest.",
        "Voltorion is an Electric-type Pokemon that can generate thunderstorms when it becomes angry.",
        "Abyssmaw is a Water/Dark-type Pokemon found lurking in the deepest underwater caverns.",
        "Blazethorn is a Fire/Grass-type Pokemon with flame-tipped thorny vines.",
        "Cinderpup is the pre-evolution of Flamorax and is often found near volcanic hot springs.",
        "Luminoth is a Bug/Psychic-type Pokemon that glows brightly at night to lure prey.",
        "Duneclaw is a Ground/Steel-type Pokemon with massive iron claws built for tunneling.",
        "Frostfang is an Ice/Dark-type Pokemon that hunts in packs across frozen tundras."
    };

    private const string CollectionName = "pokedex_knowledge";
    private const int VectorSize = 1024;

    public RagService()
    {
        _chatClient = new OllamaApiClient("http://localhost:11434", "mistral:7b");
        _embeddingGenerator = new OllamaApiClient("http://localhost:11434", "bge-m3");
        _qdrantClient = new QdrantClient("localhost", 6334);
    }

    public async Task RunAsync()
    {
        await IndexKnowledgeBaseAsync();

        Console.WriteLine("=== Pokedex RAG System ===");
        Console.WriteLine("Ask a question about Pokemon (type 'exit' to quit):\n");

        while (true)
        {
            Console.Write("You: ");
            var userQuestion = Console.ReadLine();

            if (string.IsNullOrWhiteSpace(userQuestion) || userQuestion.Equals("exit", StringComparison.OrdinalIgnoreCase))
                break;

            var questionEmbedding = await _embeddingGenerator.GenerateAsync(userQuestion);

            var searchResults = await _qdrantClient.SearchAsync(
                CollectionName,
                questionEmbedding.Vector.ToArray(),
                limit: 3
            );

            var context = string.Join("\n",
                searchResults.Select(r => r.Payload["text"].StringValue));

            Console.WriteLine($"\n  [Retrieved {searchResults.Count} relevant documents]\n");

            var prompt = $"""
                You are a helpful Pokedex assistant.
                Answer the trainer's question using ONLY the context provided below.
                If the context doesn't contain the answer, say "I don't have that information in my Pokedex."

                Context:
                {context}

                Question: {userQuestion}

                Answer:
                """;

            var messages = new List<ChatMessage>
            {
                new(ChatRole.User, prompt)
            };

            Console.Write("Assistant: ");
            await foreach (var update in _chatClient.GetStreamingResponseAsync(messages))
            {
                Console.Write(update.Text);
            }
            Console.WriteLine("\n");
        }

        Console.WriteLine("Goodbye!");
    }

    private async Task IndexKnowledgeBaseAsync()
    {
        try { await _qdrantClient.DeleteCollectionAsync(CollectionName); } catch { }

        await _qdrantClient.CreateCollectionAsync(CollectionName, new VectorParams
        {
            Size = VectorSize,
            Distance = Distance.Cosine
        });

        Console.WriteLine("Indexing knowledge base...\n");

        var docEmbeddings = await _embeddingGenerator.GenerateAsync(_knowledgeBase);

        var points = new List<PointStruct>();
        for (int i = 0; i < _knowledgeBase.Count; i++)
        {
            points.Add(new PointStruct
            {
                Id = (ulong)i,
                Vectors = docEmbeddings[i].Vector.ToArray(),
                Payload = { ["text"] = _knowledgeBase[i] }
            });
        }

        await _qdrantClient.UpsertAsync(CollectionName, points);
        Console.WriteLine($"Indexed {_knowledgeBase.Count} documents.\n");
    }
}
