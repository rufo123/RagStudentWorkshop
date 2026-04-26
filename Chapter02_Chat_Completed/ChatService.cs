using Microsoft.Extensions.AI;
using OllamaSharp;

namespace Chapter02_Chat_Completed;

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
