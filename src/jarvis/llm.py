"""Direct LLM interaction utilities without extra features like temporal context."""

from __future__ import annotations
from typing import Optional, Any, Dict, List
import requests
import os


def _is_openrouter_url(base_url: str) -> bool:
    """Check if the base URL is for OpenRouter."""
    return "openrouter" in base_url.lower()


def _get_openrouter_headers() -> Dict[str, str]:
    """Get headers for OpenRouter API calls."""
    api_key = os.environ.get("OPENROUTER_API_KEY", "")
    return {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
        "HTTP-Referer": "https://jarvis.local",
        "X-Title": "Jarvis Voice Assistant"
    }


def call_llm_direct(base_url: str, chat_model: str, system_prompt: str, user_content: str, timeout_sec: float = 10.0) -> Optional[str]:
    """Direct LLM call without temporal context, location, or other ask_coach features."""
    messages = [
        {"role": "system", "content": system_prompt},
        {"role": "user", "content": user_content}
    ]
    
    is_openrouter = _is_openrouter_url(base_url)
    
    if is_openrouter:
        # OpenRouter API format (OpenAI-compatible)
        payload = {
            "model": chat_model,
            "messages": messages,
        }
        headers = _get_openrouter_headers()
        url = f"{base_url.rstrip('/')}/chat/completions"
    else:
        # Ollama API format
        payload = {
            "model": chat_model,
            "messages": messages,
            "stream": False,
            "options": {"num_ctx": 4096},
            "think": False,
        }
        headers = {"Content-Type": "application/json"}
        url = f"{base_url.rstrip('/')}/api/chat"
    
    try:
        resp = requests.post(url, json=payload, headers=headers, timeout=timeout_sec)
        resp.raise_for_status()
        data = resp.json()
        
        if isinstance(data, dict):
            content = extract_text_from_response(data)
            if isinstance(content, str) and content.strip():
                return content
    except requests.exceptions.Timeout:
        return None
    except Exception:
        return None
    
    return None


def extract_text_from_response(data: Dict[str, Any]) -> Optional[str]:
    """Extract text from LLM response - supports multiple response formats."""
    # Preferred: Ollama chat non-stream format
    if "message" in data and isinstance(data["message"], dict):
        content = data["message"].get("content")
        if isinstance(content, str):
            return content
    
    # Fallback: OpenAI-style format (OpenRouter uses this)
    if "choices" in data and isinstance(data["choices"], list) and len(data["choices"]) > 0:
        choice = data["choices"][0]
        if isinstance(choice, dict):
            if "message" in choice and isinstance(choice["message"], dict):
                content = choice["message"].get("content")
                if isinstance(content, str):
                    return content
            elif "text" in choice:
                content = choice["text"]
                if isinstance(content, str):
                    return content
    
    # Another fallback: direct "content" field
    if "content" in data:
        content = data["content"]
        if isinstance(content, str):
            return content
    
    return None


def chat_with_messages(
    base_url: str,
    chat_model: str,
    messages: List[Dict[str, str]],
    timeout_sec: float = 30.0,
    extra_options: Optional[Dict[str, Any]] = None,
) -> Optional[Dict[str, Any]]:
    """
    Send an arbitrary messages array to the LLM and return the raw response JSON.
    Caller is responsible for interpreting assistant content (including JSON/tool calls).

    Returns the parsed JSON response dict on success, or None on error/timeout.
    """
    is_openrouter = _is_openrouter_url(base_url)
    
    if is_openrouter:
        # OpenRouter API format (OpenAI-compatible)
        payload = {
            "model": chat_model,
            "messages": messages,
        }
        headers = _get_openrouter_headers()
        url = f"{base_url.rstrip('/')}/chat/completions"
    else:
        # Ollama API format
        payload = {
            "model": chat_model,
            "messages": messages,
            "stream": False,
            "options": {"num_ctx": 4096},
            "think": False,
        }
        if extra_options and isinstance(extra_options, dict):
            payload["options"].update(extra_options)  # type: ignore
        headers = {"Content-Type": "application/json"}
        url = f"{base_url.rstrip('/')}/api/chat"

    try:
        resp = requests.post(url, json=payload, headers=headers, timeout=timeout_sec)
        resp.raise_for_status()
        data = resp.json()
        
        # Convert OpenRouter response to Ollama-like format for compatibility
        if is_openrouter and isinstance(data, dict) and "choices" in data:
            choices = data.get("choices", [])
            if choices and isinstance(choices[0], dict):
                message = choices[0].get("message", {})
                # Create Ollama-compatible structure
                data["message"] = message
        
        if isinstance(data, dict):
            return data
    except requests.exceptions.Timeout:
        return None
    except Exception:
        return None

    return None
