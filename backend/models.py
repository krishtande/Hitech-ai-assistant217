from datetime import datetime
from typing import List, Literal, Optional
from pydantic import BaseModel, Field


class ChatMessageSchema(BaseModel):
    """Schema representing an individual message in a conversation thread."""
    id: str = Field(..., description="Unique message UUID")
    role: Literal["user", "assistant"] = Field(..., description="Message participant role")
    text: str = Field(..., description="Content text of the message", max_length=32768)
    created_at: Optional[datetime] = Field(default=None, description="ISO timestamp")


class ChatStreamRequest(BaseModel):
    """Incoming payload for SSE streaming generation."""
    history: List[ChatMessageSchema] = Field(..., description="Chronological conversation history", min_length=1)
    persona: Optional[str] = Field(default=None, description="Active executive persona prompt hint", max_length=512)
    memories: List[str] = Field(default_factory=list, description="Top-k relevant memory snippets to inject", max_length=10)


class TitleRequest(BaseModel):
    """Incoming payload for generating conversation title."""
    history: List[ChatMessageSchema] = Field(..., description="Conversation messages", min_length=1)


class TitleResponse(BaseModel):
    """Title generation response."""
    title: str = Field(..., description="Generated 3-5 word executive title")


class AuthRegisterRequest(BaseModel):
    """Anonymous device registration request."""
    device_id: Optional[str] = Field(default=None, description="Client hardware UUID or generated identifier")


class AuthRegisterResponse(BaseModel):
    """Anonymous device token response."""
    token: str = Field(..., description="Short-lived signed JWT bearer token")
    device_id: str = Field(..., description="Assigned device identifier")
    expires_in_minutes: int = Field(..., description="Token lifespan in minutes")


class HealthResponse(BaseModel):
    """Service health and telemetry response."""
    status: str = Field(default="ok", description="Server status")
    provider: str = Field(..., description="Configured LLM provider")
    chat_model: str = Field(..., description="Configured active model")
    version: str = Field(default="1.0.0", description="HiTech Backend API version")


class SetApiKeyRequest(BaseModel):
    """Payload to configure or update GEMINI_API_KEY."""
    api_key: str = Field(..., description="User Gemini API key from AI Studio")


class KeyStatusResponse(BaseModel):
    """Status indicating whether a real API key is active."""
    has_key: bool = Field(..., description="Whether a valid, non-placeholder API key is active")
    provider: str = Field(..., description="Active LLM provider")
    chat_model: str = Field(..., description="Active model name")


# ==============================================================================
# Image Studio Models
# ==============================================================================

class ImageGenerateRequest(BaseModel):
    """Payload for text-to-image generation."""
    prompt: str = Field(..., min_length=1, max_length=2048, description="User's creative image prompt")
    style: str = Field(default="photorealistic", description="Preset visual style")
    aspect: str = Field(default="1:1", description="Aspect ratio preset: 1:1, 4:5, 9:16, 16:9")
    seed: Optional[int] = Field(default=None, description="Optional seed for reproducible generation")
    negative_prompt: Optional[str] = Field(default=None, description="Optional negative prompt tags")
    magic_prompt: bool = Field(default=True, description="Whether to run LLM Magic Prompt enhancement & translation")
    variants: int = Field(default=1, ge=1, le=4, description="Number of image variants to generate (1-4)")


class ImageGenerateResponse(BaseModel):
    """Image generation result payload."""
    status: str = Field(default="ok", description="Status code")
    images: List[str] = Field(..., description="List of base64-encoded image payloads")
    mime_type: str = Field(default="image/png", description="Image MIME type")
    seed: int = Field(..., description="Active seed used")
    provider: str = Field(..., description="Provider that generated the image")
    model: str = Field(..., description="Model identifier used")
    original_prompt: str = Field(..., description="Original user prompt")
    final_prompt: str = Field(..., description="Enhanced final prompt sent to model")
    negative_prompt: str = Field(default="", description="Negative prompt used")
    is_mock: bool = Field(default=False, description="True if output is mock simulation")
    latency_ms: int = Field(default=0, description="Processing duration in ms")
    quota_remaining: Optional[int] = Field(default=None, description="Daily images remaining on quota")


class ImageEditResponse(BaseModel):
    """Image edit result payload."""
    status: str = Field(default="ok", description="Status code")
    image: str = Field(..., description="Base64-encoded edited image")
    mime_type: str = Field(default="image/png", description="Image MIME type")
    provider: str = Field(..., description="Provider that performed the edit")
    model: str = Field(..., description="Model identifier used")
    instruction: str = Field(..., description="Original edit instruction")
    final_instruction: str = Field(..., description="Refined prompt instruction used")
    is_mock: bool = Field(default=False, description="True if output is mock simulation")
    latency_ms: int = Field(default=0, description="Processing duration in ms")


class ImageDescribeResponse(BaseModel):
    """Image analysis and description response."""
    prompt: str = Field(..., description="Detailed descriptive prompt suitable for re-generation")
    tags: List[str] = Field(default_factory=list, description="Visual descriptive tags")
    subjects: List[str] = Field(default_factory=list, description="Main detected subjects")
    colors: List[str] = Field(default_factory=list, description="Dominant color palette")


class MagicPromptRequest(BaseModel):
    """Payload to enhance and translate a user prompt."""
    prompt: str = Field(..., min_length=1, max_length=2048)
    style: str = Field(default="photorealistic")
    aspect: str = Field(default="1:1")


class MagicPromptResponse(BaseModel):
    """Magic prompt enhancement output."""
    original_prompt: str
    detected_language: str
    translated_subject: str
    enhanced_prompt: str
    negative_prompt: str


class IntentRouteRequest(BaseModel):
    """Payload to route user intent."""
    prompt: str = Field(..., min_length=1)
    has_image: bool = Field(default=False)
    has_previous_image: bool = Field(default=False)


class IntentRouteResponse(BaseModel):
    """Result of intent classification."""
    intent: Literal["GENERATE_NEW", "EDIT_UPLOADED", "CONTINUE_EDIT"]
    explanation: str
    refined_instruction: str
    edit_supported: bool

