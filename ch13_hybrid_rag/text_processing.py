"""GraphDuck Chapter 13: Hybrid RAG Pipeline - Text Processing Functions"""

from typing import List, Dict, Any
import re


def chunk_text(text: str, chunk_size: int = 256, overlap: int = 64) -> List[str]:
    """
    Split text into overlapping chunks.
    """
    words = text.split()
    chunks = []
    for i in range(0, len(words), chunk_size - overlap):
        chunk = ' '.join(words[i:i + chunk_size])
        chunks.append(chunk)
    return chunks


def extract_entities_simple(text: str) -> List[Dict[str, str]]:
    """
    Simple entity extraction based on capitalization and common patterns.
    In production, use an NER model like spaCy or call an LLM.
    """
    entities = []
    # Simplified: find capitalized phrases (likely proper nouns)
    pattern = r'\b[A-Z][a-z]+(?:\s[A-Z][a-z]+)*\b'
    matches = re.finditer(pattern, text)
    seen = set()
    for match in matches:
        entity_name = match.group()
        if entity_name not in seen and len(entity_name) > 2:
            entities.append({
                'name': entity_name,
                'type': 'unknown',
                'position': match.start()
            })
            seen.add(entity_name)
    return entities


def extract_relationships_simple(text: str, entities: List[Dict]) -> List[Dict]:
    """
    Simple relationship extraction based on co-occurrence.
    In production, use a relation extraction model.
    """
    relationships = []
    entity_names = [e['name'] for e in entities]

    # If two entities appear in the same chunk, they're related
    for i, e1 in enumerate(entity_names):
        for e2 in entity_names[i+1:]:
            if e1 in text and e2 in text:
                relationships.append({
                    'source': e1,
                    'target': e2,
                    'type': 'co_occurs'
                })

    return relationships
