import SwiftAIProvider

/// Endpoint metadata from the published npm model catalog. No credentials are required.
public func cohereModelCapabilities(_ modelID: String) -> AIModelCapabilityDescription? {
    publishedModelCatalog.description(for: modelID)
}

// Source: @ai-sdk/cohere@4.0.97 published model capability lookup.
private let publishedModelCatalog = try! AIModelCapabilityCatalog(
    provider: "cohere",
    groupsJSON: #"""
    [
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": false
              },
              "objectGeneration": false,
              "reasoning": {
                "maxBudget": 32768,
                "support": false
              },
              "sampling": {
                "logprobs": false,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": false,
                "usage": false
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": false
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": false
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": false
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": false
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "c4ai-aya-expanse-32b"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": true
              },
              "objectGeneration": false,
              "reasoning": {
                "maxBudget": 32768,
                "support": false
              },
              "sampling": {
                "logprobs": true,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": false,
                "usage": false
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": true
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": false
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": false
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "c4ai-aya-vision-32b"
        ]
      },
      {
        "endpoints": {
          "transcription": {
            "capabilities": {
              "cleanTranscripts": false,
              "duration": false,
              "language": false,
              "languageDetection": false,
              "segments": false,
              "streaming": false,
              "transcription": true,
              "wordTimestamps": false
            },
            "operation": "transcription",
            "providerOptions": {
              "language": {
                "description": "Input audio language in ISO-639-1 format, or 'auto' to detect it.",
                "support": {
                  "condition": "Required: the model does not detect the language automatically."
                }
              },
              "temperature": {
                "description": "Sampling temperature, between zero and one.",
                "support": true
              },
              "transcriptMode": {
                "description": "Verbatim transcript, or a clean one without disfluencies.",
                "support": {
                  "condition": "Only 'verbatim' is supported."
                }
              }
            }
          }
        },
        "modelIDs": [
          "cohere-transcribe-03-2026",
          "cohere-transcribe-arabic-07-2026"
        ]
      },
      {
        "endpoints": {
          "transcription": {
            "capabilities": {
              "cleanTranscripts": true,
              "duration": true,
              "language": {
                "condition": "Returned when a language code is requested. A language detected with 'auto' is not reported."
              },
              "languageDetection": true,
              "segments": false,
              "streaming": false,
              "transcription": true,
              "wordTimestamps": true
            },
            "operation": "transcription",
            "providerOptions": {
              "language": {
                "description": "Input audio language in ISO-639-1 format, or 'auto' to detect it.",
                "support": true
              },
              "temperature": {
                "description": "Sampling temperature, between zero and one.",
                "support": true
              },
              "transcriptMode": {
                "description": "Verbatim transcript, or a clean one without disfluencies.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "cohere-transcribe-2.0",
          "cohere-transcribe-2.0-nano"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": false
              },
              "objectGeneration": true,
              "reasoning": {
                "maxBudget": 32768,
                "support": false
              },
              "sampling": {
                "logprobs": false,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": true,
                "usage": true
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": true
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": false
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": {
                  "condition": "'OFF' is not supported."
                }
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": true
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "command-a-03-2025",
          "command-nightly"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": true
              },
              "objectGeneration": true,
              "reasoning": {
                "maxBudget": 32768,
                "support": true
              },
              "sampling": {
                "logprobs": true,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": true,
                "usage": true
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": true
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": true
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": true
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "command-a-plus-05-2026"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": false
              },
              "objectGeneration": true,
              "reasoning": {
                "maxBudget": 32768,
                "support": true
              },
              "sampling": {
                "logprobs": false,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": true,
                "usage": true
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": true
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": false
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": {
                  "condition": "'OFF' is not supported."
                }
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": true
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "command-a-reasoning-08-2025"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": false
              },
              "objectGeneration": true,
              "reasoning": {
                "maxBudget": 32768,
                "support": false
              },
              "sampling": {
                "logprobs": false,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": true,
                "usage": true
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": true
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": false
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": {
                  "condition": "'OFF' is not supported."
                }
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": false
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "command-a-translate-08-2025"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": true
              },
              "objectGeneration": true,
              "reasoning": {
                "maxBudget": 32768,
                "support": false
              },
              "sampling": {
                "logprobs": true,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": false,
                "usage": false
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": true
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": {
                  "condition": "'OFF' is not supported."
                }
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": false
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "command-a-vision-07-2025"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": false
              },
              "objectGeneration": true,
              "reasoning": {
                "maxBudget": 32768,
                "support": false
              },
              "sampling": {
                "logprobs": true,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": true,
                "usage": true
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": true
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": true
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": true
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "command-r-08-2024",
          "command-r-plus-08-2024"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": false
              },
              "objectGeneration": true,
              "reasoning": {
                "maxBudget": 32768,
                "support": false
              },
              "sampling": {
                "logprobs": true,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": true,
                "usage": true
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": true
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": {
                  "condition": "'OFF' is not supported."
                }
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": true
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "command-r7b-12-2024",
          "command-r7b-arabic-02-2025"
        ]
      },
      {
        "endpoints": {
          "embedding": {
            "capabilities": {
              "customDimensions": false,
              "defaultDimensions": 384,
              "dimensions": [
                384
              ],
              "embeddingTypes": [
                "float",
                "int8",
                "uint8",
                "binary",
                "ubinary"
              ],
              "imageInput": {
                "condition": "One image per call, without text, and with inputType: 'image'."
              },
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
              "content": {
                "description": "Per-value image content for image and mixed inputs.",
                "support": {
                  "condition": "One image per call, without text, and with inputType: 'image'."
                }
              },
              "embeddingType": {
                "description": "Embedding format returned by the API.",
                "support": true
              },
              "inputType": {
                "description": "Intended use of the input embeddings.",
                "support": true
              },
              "outputDimension": {
                "description": "Output embedding dimensions.",
                "support": false
              },
              "truncate": {
                "description": "How to truncate inputs exceeding the token limit.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "embed-english-light-v3.0",
          "embed-multilingual-light-v3.0"
        ]
      },
      {
        "endpoints": {
          "embedding": {
            "capabilities": {
              "customDimensions": false,
              "defaultDimensions": 1024,
              "dimensions": [
                1024
              ],
              "embeddingTypes": [
                "float",
                "int8",
                "uint8",
                "binary",
                "ubinary"
              ],
              "imageInput": {
                "condition": "One image per call, without text, and with inputType: 'image'."
              },
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
              "content": {
                "description": "Per-value image content for image and mixed inputs.",
                "support": {
                  "condition": "One image per call, without text, and with inputType: 'image'."
                }
              },
              "embeddingType": {
                "description": "Embedding format returned by the API.",
                "support": true
              },
              "inputType": {
                "description": "Intended use of the input embeddings.",
                "support": true
              },
              "outputDimension": {
                "description": "Output embedding dimensions.",
                "support": false
              },
              "truncate": {
                "description": "How to truncate inputs exceeding the token limit.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "embed-english-v3.0",
          "embed-multilingual-v3.0"
        ]
      },
      {
        "endpoints": {
          "embedding": {
            "capabilities": {
              "customDimensions": true,
              "defaultDimensions": 1536,
              "dimensions": [
                256,
                512,
                1024,
                1536
              ],
              "embeddingTypes": [
                "float",
                "int8",
                "uint8",
                "binary",
                "ubinary"
              ],
              "imageInput": true,
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
              "content": {
                "description": "Per-value image content for image and mixed inputs.",
                "support": true
              },
              "embeddingType": {
                "description": "Embedding format returned by the API.",
                "support": true
              },
              "inputType": {
                "description": "Intended use of the input embeddings.",
                "support": true
              },
              "outputDimension": {
                "description": "Output embedding dimensions.",
                "support": true
              },
              "truncate": {
                "description": "How to truncate inputs exceeding the token limit.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "embed-v4.0"
        ]
      },
      {
        "endpoints": {
          "embedding": {
            "capabilities": {
              "customDimensions": true,
              "defaultDimensions": 2048,
              "dimensions": [
                256,
                512,
                768,
                1024,
                1536,
                2048
              ],
              "embeddingTypes": [
                "float",
                "int8",
                "uint8",
                "binary",
                "ubinary"
              ],
              "imageInput": true,
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
              "content": {
                "description": "Per-value image content for image and mixed inputs.",
                "support": true
              },
              "embeddingType": {
                "description": "Embedding format returned by the API.",
                "support": true
              },
              "inputType": {
                "description": "Intended use of the input embeddings.",
                "support": true
              },
              "outputDimension": {
                "description": "Output embedding dimensions.",
                "support": true
              },
              "truncate": {
                "description": "How to truncate inputs exceeding the token limit.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "embed-v5.0-fast",
          "embed-v5.0-pro"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": false
              },
              "objectGeneration": false,
              "reasoning": {
                "maxBudget": 32768,
                "support": true
              },
              "sampling": {
                "logprobs": true,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": true,
                "usage": true
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": false
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": true
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": true
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "north-mini-code-1.0"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": false
              },
              "objectGeneration": false,
              "reasoning": {
                "maxBudget": 32768,
                "support": false
              },
              "sampling": {
                "logprobs": true,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": false,
                "usage": false
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": false
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": true
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": false
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "north-small-translate-1.0"
        ]
      },
      {
        "endpoints": {
          "reranking": {
            "capabilities": {
              "documents": {
                "object": {
                  "condition": "Objects are converted to JSON strings with a compatibility warning."
                },
                "text": true
              },
              "relevantSpans": false,
              "topN": true
            },
            "operation": "reranking",
            "providerOptions": {
              "maxTokensPerDoc": {
                "description": "Token limit for each document.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "relevantSpans": {
                "description": "Return the most relevant spans of each document.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "rerank-english-v3.0",
          "rerank-multilingual-v3.0",
          "rerank-v3.5",
          "rerank-v4.0-fast",
          "rerank-v4.0-pro"
        ]
      },
      {
        "endpoints": {
          "reranking": {
            "capabilities": {
              "documents": {
                "object": {
                  "condition": "Objects are converted to JSON strings with a compatibility warning."
                },
                "text": true
              },
              "relevantSpans": true,
              "topN": true
            },
            "operation": "reranking",
            "providerOptions": {
              "maxTokensPerDoc": {
                "description": "Token limit for each document.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "relevantSpans": {
                "description": "Return the most relevant spans of each document.",
                "support": true
              }
            }
          }
        },
        "modelIDs": [
          "rerank-v5.0-fast",
          "rerank-v5.0-pro"
        ]
      },
      {
        "endpoints": {
          "chat": {
            "capabilities": {
              "inputs": {
                "audio": false,
                "image": false
              },
              "objectGeneration": false,
              "reasoning": {
                "maxBudget": 32768,
                "support": false
              },
              "sampling": {
                "logprobs": true,
                "temperature": "unknown",
                "topP": "unknown"
              },
              "tools": {
                "streaming": "unknown",
                "usage": "unknown"
              }
            },
            "operation": "language",
            "providerOptions": {
              "citationOptions": {
                "description": "How citations are generated for documents.",
                "support": true
              },
              "logprobs": {
                "description": "Return the log probabilities of the generated tokens.",
                "support": true
              },
              "priority": {
                "description": "Request processing priority.",
                "support": true
              },
              "safetyMode": {
                "description": "Safety instruction that is inserted into the prompt.",
                "support": {
                  "condition": "'OFF' is not supported."
                }
              },
              "strictTools": {
                "description": "Force tool calls to follow the tool definitions strictly.",
                "support": false
              },
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": false
              }
            }
          }
        },
        "modelIDs": [
          "tiny-aya-earth",
          "tiny-aya-fire",
          "tiny-aya-global",
          "tiny-aya-water"
        ]
      }
    ]
    """#
)
