# Chapter 5 — Full RAG Pipeline

In this final chapter you will combine everything into a complete **Retrieval-Augmented Generation** pipeline!

> ℹ️ **Catch-up:** If you didn't finish earlier chapters, no worries — just make sure the prerequisites are installed before continuing.

---

## How the RAG pipeline works

```
1. Load documents and embed them → store in Qdrant
2. User asks a question
3. Embed the question → search Qdrant for relevant documents
4. Send the question + relevant documents to mistral:7b
5. The model answers using the provided context
```

The magic is in step 4: we give the LLM **context it wouldn't otherwise have**.

---

## 5.1 Look at the project

This project includes:
- `Program.cs` — the file you will edit

---

## 5.2 Create the RagService class

**Create a new file** called `RagService.cs` in the project folder.

### Step A — Define the class and constructor

```csharp
using Microsoft.Extensions.AI;
using OllamaSharp;
using Qdrant.Client;
using Qdrant.Client.Grpc;

namespace Chapter05_Rag;

public class RagService
{
    private readonly IChatClient _chatClient;
    private readonly IEmbeddingGenerator<string, Embedding<float>> _embeddingGenerator;
    private readonly QdrantClient _qdrantClient;

    public RagService()
    {
        _chatClient = new OllamaApiClient("http://localhost:11434", "mistral:7b");
        _embeddingGenerator = new OllamaApiClient("http://localhost:11434", "bge-m3");
        _qdrantClient = new QdrantClient("localhost", 6334);
    }
}
```

### Step B — Add the knowledge base and indexing method

```csharp
private readonly List<string> _knowledgeBase = new()
{
    "Flamorax is a Fire-type Pokémon that evolves from Cinderpup at level 16.",
    "Glaciveil is an Ice/Fairy-type Pokémon known for creating blizzards with its crystalline veil.",
    "Thornbeak is a Grass/Flying-type Pokémon that nests in the tallest trees of Verdalon Forest.",
    "Voltorion is an Electric-type Pokémon that can generate thunderstorms when it becomes angry.",
    "Abyssmaw is a Water/Dark-type Pokémon found lurking in the deepest underwater caverns.",
    "Blazethorn is a Fire/Grass-type Pokémon with flame-tipped thorny vines.",
    "Cinderpup is the pre-evolution of Flamorax and is often found near volcanic hot springs.",
    "Luminoth is a Bug/Psychic-type Pokémon that glows brightly at night to lure prey.",
    "Duneclaw is a Ground/Steel-type Pokémon with massive iron claws built for tunneling.",
    "Frostfang is an Ice/Dark-type Pokémon that hunts in packs across frozen tundras."
};

private const string CollectionName = "pokedex_knowledge";
private const int VectorSize = 1024;

private async Task IndexKnowledgeBaseAsync()
{
    // Recreate the collection for a clean start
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
```

### Step C — Add the RunAsync method with the RAG query loop

```csharp
public async Task RunAsync()
{
    await IndexKnowledgeBaseAsync();

    Console.WriteLine("=== Pokédex RAG System ===");
    Console.WriteLine("Ask a question about Pokémon (type 'exit' to quit):\n");

    while (true)
    {
        Console.Write("You: ");
        var userQuestion = Console.ReadLine();

        if (string.IsNullOrWhiteSpace(userQuestion) || userQuestion.Equals("exit", StringComparison.OrdinalIgnoreCase))
            break;

        // Step 1: Embed the question
        var questionEmbedding = await _embeddingGenerator.GenerateAsync(userQuestion);

        // Step 2: Search for relevant documents
        var searchResults = await _qdrantClient.SearchAsync(
            CollectionName,
            questionEmbedding.Vector.ToArray(),
            limit: 3
        );

        // Step 3: Build context from search results
        var context = string.Join("\n",
            searchResults.Select(r => r.Payload["text"].StringValue));

        Console.WriteLine($"\n  [Retrieved {searchResults.Count} relevant documents]\n");

        // Step 4: Send question + context to the LLM
        var prompt = $"""
            You are a helpful Pokédex assistant.
            Answer the trainer's question using ONLY the context provided below.
            If the context doesn't contain the answer, say "I don't have that information in my Pokédex."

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
```

---

### Full RagService.cs

```csharp
using Microsoft.Extensions.AI;
using OllamaSharp;
using Qdrant.Client;
using Qdrant.Client.Grpc;

namespace Chapter05_Rag;

public class RagService
{
    private readonly IChatClient _chatClient;
    private readonly IEmbeddingGenerator<string, Embedding<float>> _embeddingGenerator;
    private readonly QdrantClient _qdrantClient;

    private readonly List<string> _knowledgeBase = new()
    {
        "Flamorax is a Fire-type Pokémon that evolves from Cinderpup at level 16.",
        "Glaciveil is an Ice/Fairy-type Pokémon known for creating blizzards with its crystalline veil.",
        "Thornbeak is a Grass/Flying-type Pokémon that nests in the tallest trees of Verdalon Forest.",
        "Voltorion is an Electric-type Pokémon that can generate thunderstorms when it becomes angry.",
        "Abyssmaw is a Water/Dark-type Pokémon found lurking in the deepest underwater caverns.",
        "Blazethorn is a Fire/Grass-type Pokémon with flame-tipped thorny vines.",
        "Cinderpup is the pre-evolution of Flamorax and is often found near volcanic hot springs.",
        "Luminoth is a Bug/Psychic-type Pokémon that glows brightly at night to lure prey.",
        "Duneclaw is a Ground/Steel-type Pokémon with massive iron claws built for tunneling.",
        "Frostfang is an Ice/Dark-type Pokémon that hunts in packs across frozen tundras."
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

        Console.WriteLine("=== Pokédex RAG System ===");
        Console.WriteLine("Ask a question about Pokémon (type 'exit' to quit):\n");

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
                You are a helpful Pokédex assistant.
                Answer the trainer's question using ONLY the context provided below.
                If the context doesn't contain the answer, say "I don't have that information in my Pokédex."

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
```

---

## 5.3 Update Program.cs

```csharp
using Chapter05_Rag;

var ragService = new RagService();
await ragService.RunAsync();
```

---

## 5.4 Run it

Make sure both Ollama and Qdrant are running, then:

```bash
dotnet run
```

Try these questions:
- "What type is Flamorax?"
- "Where does Thornbeak live?"
- "Which Pokémon can create thunderstorms?"
- "What is the meaning of life?" (the model should say it doesn't have that info!)

---

## 5.5 Experiment (optional)

- Add more Pokémon entries to the knowledge base (invent your own!)
- Change the system prompt — make the assistant respond like a sassy Professor Oak
- Increase or decrease the number of retrieved documents (`limit`) — how does it affect quality?
- Try asking in a different language — does it still work? (Remember, `bge-m3` is multilingual!)

---

## 🎉 Workshop complete!

Congratulations! You have built a complete RAG system from scratch:

1. ✅ Connected to a local LLM (Chapter 2)
2. ✅ Generated text embeddings (Chapter 3)
3. ✅ Stored and searched vectors in Qdrant (Chapter 4)
4. ✅ Combined everything into a RAG pipeline (Chapter 5)

### What's next?

- Load real documents (PDFs, web pages) instead of hardcoded strings
- Add chunking — split long documents into smaller pieces before embedding
- Build a web UI with ASP.NET
- Try different models and embedding models
- Explore Semantic Kernel for more advanced AI orchestration
