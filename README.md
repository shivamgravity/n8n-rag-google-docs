# Google Docs Q&A Bot (RAG Pipeline)

This project implements a fully functional **Retrieval-Augmented Generation (RAG)** pipeline using **n8n**, **Supabase**, and **Google Drive**. It enables users to perform natural language question-answering operations on specific Google Documents.

The system automatically watches for document updates, processes the content into vector embeddings, and uses a Large Language Model (LLM) to generate accurate, context-aware responses.

## 🚀 Project Overview

The objective of this project was to build a zero-cost, local-first RAG architecture that bridges the gap between static documents and dynamic AI interaction.

### Key Features
* **Event-Driven Ingestion:** Automatically triggers an update pipeline whenever a target Google Doc is modified.
* **Smart Chunking:** Splits long documents into semantically meaningful chunks (500 characters) to optimize retrieval accuracy.
* **Vector Storage:** Leverages **Supabase (pgvector)** for high-performance vector similarity search.
* **Cost-Efficient Stack:** Utilizing entirely free tiers of powerful tools:
    * **Automation:** n8n (Self-hosted via Docker)
    * **Embeddings:** Hugging Face Inference API (`BAAI/bge-small-en-v1.5`)
    * **LLM:** Groq (`Llama-3.1-8b-instant`)
    * **Database:** Supabase (PostgreSQL)

---

## 🏗️ System Architecture

The solution is divided into two distinct n8n workflows:

### 1. The Ingestion Pipeline (ETL)
This workflow handles the Extract, Transform, and Load process.

1.  **Trigger:** Google Drive Trigger watches for `file:updated` events on specific File IDs.
2.  **Extract:** The Google Docs node retrieves the raw text content.
3.  **Transform (Chunking):** A Code node splits the text into 500-character overlapping chunks to ensure context preservation.
4.  **Transform (Embedding):** The text chunks are sent to the **Hugging Face Inference API** to generate 384-dimensional vectors.
5.  **Load:** The text chunks and their corresponding vectors are inserted into the Supabase `documents` table.

### 2. The Chat Pipeline (RAG)
This workflow handles user interaction and generation.

1.  **Interface:** A Chat Trigger initiates the flow when a user sends a message.
2.  **Embed Query:** The user's question is converted into a vector using the *same* embedding model (`bge-small-en-v1.5`).
3.  **Vector Search:** An HTTP Request calls a custom Supabase RPC function (`match_documents`) to find the top 3 most similar text chunks.
4.  **Context Construction:** A Code node merges the retrieved chunks into a single context string.
5.  **Generation:** The context and the user's question are sent to **Groq (Llama 3)** with a system prompt enforcing the use of provided context.
6.  **Response:** The final answer is parsed and returned to the chat window.

---

## 🛠️ Prerequisites

Before running this project, ensure you have the following:

* **n8n:** Installed locally via Docker (`docker run -p 5678:5678 n8nio/n8n`).
* **Supabase Account:** With a project created and the `vector` extension enabled.
* **Google Cloud Project:** With Google Drive API enabled and OAuth 2.0 credentials configured.
* **Groq API Key:** For LLM inference.
* **Hugging Face Access Token:** For embedding generation.

---

## ⚙️ Setup & Installation

### 1. Database Schema (Supabase)
Run the following SQL script in your Supabase SQL Editor to set up the vector store:

```sql
-- Enable vector extension
create extension if not exists vector;

-- Create documents table
create table documents (
  id bigserial primary key,
  content text,
  metadata jsonb,
  embedding vector(384) -- Dimension must match the model (384 for bge-small)
);

-- Create similarity search function
create or replace function match_documents (
  query_embedding vector(384),
  match_threshold float,
  match_count int
)
returns table (
  id bigint,
  content text,
  similarity float
)
language plpgsql
as $$
begin
  return query
  select
    documents.id,
    documents.content,
    1 - (documents.embedding <=> query_embedding) as similarity
  from documents
  where 1 - (documents.embedding <=> query_embedding) > match_threshold
  order by documents.embedding <=> query_embedding
  limit match_count;
end;
$$;
```

### 2. Import Workflows
* Navigate to the `workflows/` folder in this repository.
* Open your n8n dashboard (`http://localhost:5678`).
* Create a new workflow and select **"Import from File"**.
* Import `ingestion_workflow.json` and `chat_workflow.json`.

### 3. Configure Credentials in n8n
You must set up the following credentials within n8n:
* **Google Drive OAuth2 API:** Requires Client ID and Secret from Google Cloud Console.
* **Supabase API:** Requires Project URL and Anon Key.
* **Hugging Face API:** Requires Access Token.
* **Groq (Header Auth):** Use `Authorization` header with value `Bearer <your_groq_key>`.

## 🏃‍♂️ How to Use

### 1. Ingestion Mode
1. Open your target Google Document.
2. Make an edit (or ensure the file ID is set in the trigger).
3. The n8n **Ingestion Pipeline** will trigger automatically (or can be run manually).
4. Check your Supabase `documents` table to verify new rows have been added.

### 2. Chat Mode
1. Open the **Chat Pipeline** in n8n.
2. Click the **"Chat"** button in the Chat Trigger node.
3. Ask a question related to your document (e.g., "*What is the launch date for Project Falcon?*").
4. The bot will retrieve the relevant context and provide a precise answer.

## 🔍 Troubleshooting

* **JSON Errors in Supabase Node:** Ensure you are using the "Expression" mode for the body parameter and that the embedding array is strictly formatted as a JSON array `[...]`.
* **Hugging Face 404/Error:** Ensure you are using the correct model URL: `https://router.huggingface.co/models/BAAI/bge-small-en-v1.5` and that your token has "Inference" permissions.
* **Chat Output is Raw JSON:** Use an "Edit Fields" node before the final webhook response to extract only the `message.content` string.

## 🔮 Future Improvements

* **Multi-Document Support:** Add logic to filter vector searches by document filename or metadata.
* **Chat History:** Implement session memory (using Postgres or Redis) to allow follow-up questions.
* **Hybrid Search:** Combine keyword search with vector search for better accuracy on specific terms.