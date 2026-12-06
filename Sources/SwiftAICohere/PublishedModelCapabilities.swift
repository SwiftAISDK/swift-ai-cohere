import SwiftAIProvider

/// Endpoint metadata from the published npm model catalog. No credentials are required.
public func cohereModelCapabilities(_ modelID: String) -> AIModelCapabilityDescription? {
    publishedModelCatalog.description(for: modelID)
}

// Source: @ai-sdk/cohere@4.0.91 published model capability lookup.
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
                "support": "unknown"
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
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": "unknown"
              }
            }
          }
        },
        "modelIDs": [
          "command",
          "command-light",
          "command-light-nightly",
          "command-nightly"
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
                "support": "unknown"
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
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": "unknown"
              }
            }
          }
        },
        "modelIDs": [
          "command-a-03-2025",
          "command-r",
          "command-r-03-2024",
          "command-r-08-2024",
          "command-r-plus",
          "command-r-plus-04-2024",
          "command-r7b-12-2024"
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
                "image": true
              },
              "objectGeneration": true,
              "reasoning": {
                "maxBudget": 32768,
                "support": "unknown"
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
              "thinking": {
                "description": "Enable or disable reasoning and set its token budget.",
                "support": "unknown"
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
          "embedding": {
            "capabilities": {
              "customDimensions": false,
              "defaultDimensions": 1024,
              "dimensions": [
                1024
              ],
              "embeddingTypes": [
                "float"
              ],
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
              "embeddingType": {
                "description": "Embedding format returned by the API.",
                "support": {
                  "condition": "Only embeddingType: 'float' is supported."
                }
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
          "embed-english-light-v2.0"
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
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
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
              "defaultDimensions": 4096,
              "dimensions": [
                4096
              ],
              "embeddingTypes": [
                "float"
              ],
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
              "embeddingType": {
                "description": "Embedding format returned by the API.",
                "support": {
                  "condition": "Only embeddingType: 'float' is supported."
                }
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
          "embed-english-v2.0"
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
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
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
              "customDimensions": false,
              "defaultDimensions": 768,
              "dimensions": [
                768
              ],
              "embeddingTypes": [
                "float"
              ],
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
              "embeddingType": {
                "description": "Embedding format returned by the API.",
                "support": {
                  "condition": "Only embeddingType: 'float' is supported."
                }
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
          "embed-multilingual-v2.0"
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
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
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
              "maxEmbeddingsPerCall": 96,
              "supportsParallelCalls": true
            },
            "operation": "embedding",
            "providerOptions": {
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
          "reranking": {
            "capabilities": {
              "documents": {
                "object": {
                  "condition": "Objects are converted to JSON strings with a compatibility warning."
                },
                "text": true
              },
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
      }
    ]
    """#
)
