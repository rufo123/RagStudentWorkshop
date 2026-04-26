# Chapter 2 — Your First Chat with an LLM

In this chapter you will write a C# console app that talks to the **Ollama** server running on your machine.

> ℹ️ **Catch-up:** If you didn't finish Chapter 1, don't worry — just make sure the prerequisites are installed before continuing.

---

## What you will learn

- How to add the **Microsoft.Extensions.AI** and **OllamaSharp** NuGet packages
- How to create a chat client that connects to your local Ollama instance
- How to send a prompt and receive a streamed response
- How to structure your code using a proper **OOP class**

---

## 2.1 Create the project (already done for you)

The project is already set up in this folder. Open `Chapter02_Chat.csproj` in Visual Studio or navigate here in your terminal.

Take a look at the `.csproj` file — notice the NuGet packages that are referenced:

- `Microsoft.Extensions.AI` — a unified abstraction for AI services
- `OllamaSharp` — a .NET client for Ollama that implements the `Microsoft.Extensions.AI` interfaces (`IChatClient`, `IEmbeddingGenerator`)

---

## 2.2 Create the ChatService class

Instead of putting all code in `Program.cs`, we will follow good OOP practices and create a dedicated class.

**Create a new file** called `ChatService.cs` in the project folder.

### Step A — Define the class and constructor

```csharp
using Microsoft.Extensions.AI;
using OllamaSharp;

namespace Chapter02_Chat;

public class ChatService
{
    private readonly IChatClient _chatClient;

    public ChatService()
    {
        // Connect to Ollama running on localhost
        // OllamaApiClient directly implements IChatClient from Microsoft.Extensions.AI
        _chatClient = new OllamaApiClient("http://localhost:11434", "mistral:7b");
    }
}
```

### Step B — Add the RunAsync method

Add this method inside the `ChatService` class:

```csharp
public async Task RunAsync()
{
    // Create the conversation with a single user message
    var messages = new List<ChatMessage>
    {
        new(ChatRole.User, "What is Retrieval-Augmented Generation? Explain in 3 sentences.")
    };

    Console.WriteLine("Asking mistral:7b ...\n");

    // Stream the response token by token
    await foreach (var update in _chatClient.GetStreamingResponseAsync(messages))
    {
        Console.Write(update.Text);
    }

    Console.WriteLine("\n\nDone!");
}
```

### Full ChatService.cs

Your file should look like this:

```csharp
using Microsoft.Extensions.AI;
using OllamaSharp;

namespace Chapter02_Chat;

public class ChatService
{
    private readonly IChatClient _chatClient;

    public ChatService()
    {
        _chatClient = new OllamaApiClient("http://localhost:11434", "mistral:7b");
    }

    public async Task RunAsync()
    {
        var messages = new List<ChatMessage>
        {
            new(ChatRole.User, "What is Retrieval-Augmented Generation? Explain in 3 sentences.")
        };

        Console.WriteLine("Asking mistral:7b ...\n");

        await foreach (var update in _chatClient.GetStreamingResponseAsync(messages))
        {
            Console.Write(update.Text);
        }

        Console.WriteLine("\n\nDone!");
    }
}
```

---

## 2.3 Update Program.cs

Open `Program.cs` and replace its contents to call your new class:

```csharp
using Chapter02_Chat;

var chatService = new ChatService();
await chatService.RunAsync();
```

That's it! `Program.cs` stays clean and simple — the logic lives in `ChatService`.

---

## 2.4 Run it

```bash
dotnet run
```

You should see the model's answer appearing word by word in your terminal! 🎉

---

## 2.5 Experiment (optional)

- Change the prompt to something else — try asking about your favourite topic!
- Try removing the streaming and using `GetResponseAsync` instead — what changes?
- What happens if Ollama is not running? (Hint: try stopping the Ollama service first)

---

## ✅ Chapter complete!

You now have a working connection to a local LLM from C#. In the next chapter we will learn about **text embeddings** — turning words into numbers so we can search through documents.

👉 Continue to **Chapter 3 — Text Embeddings**
