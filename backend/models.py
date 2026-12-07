from datetime import datetime
from typing import Annotated, List, Literal, Optional
from pydantic import BaseModel, Field, StringConstraints, field_validator


_NonEmptyStr = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1)]


def _require_non_blank(v: str, field_name: str = "value") -> str:
    cleaned = v.strip()
    if not cleaned:
        raise ValueError(f"{field_name} cannot be blank")
    return cleaned


class ChatMessageSchema(BaseModel):
    """Schema representing an individual message in a conversation thread."""
    id: str = Field(..., min_length=1, max_length=128, description="Unique message UUID")
    role: Literal["user", "assistant"] = Field(..., description="Message participant role")
    text: str = Field(..., min_length=1, max_length=32768, description="Content text of the message")
    created_at: Optional[datetime] = Field(default=None, description="ISO timestamp")

    @field_validator("id", "text")
    @classmethod
    def _validate_non_blank(cls, v: str, info) -> str:
        return _require_non_blank(v, info.field_name)


class ChatStreamRequest(BaseModel):
    """Incoming payload for SSE streaming generation."""
    history: List[ChatMessageSchema] = Field(
        ..., description="Chronological conversation history", min_length=1, max_length=100
    )
    persona: Optional[str] = Field(default=None, description="Active executive persona prompt hint", max_length=512)
    memories: List[Annotated[str, StringConstraints(min_length=1, max_length=2048)]] = Field(
        default_factory=list, description="Top-k relevant memory snippets to inject", max_length=10
    )
    mode: Literal["factual", "creative"] = Field(
        default="factual",
        description="Generation mode: 'factual' (temperature 0.4) or 'creative' (temperature 0.8)",
    )


class TitleRequest(BaseModel):
    """Incoming payload for generating conversation title."""
    history: List[ChatMessageSchema] = Field(..., description="Conversation messages", min_length=1, max_length=100)


class TitleResponse(BaseModel):
    """Title generation response."""
    title: str = Field(..., description="Generated 3-5 word executive title")


class FollowUpsRequest(BaseModel):
    """Incoming payload for generating 3 contextual follow-up suggestions."""
    history: List[ChatMessageSchema] = Field(..., description="Conversation messages", min_length=1, max_length=100)
    language: Optional[str] = Field(default=None, max_length=32, description="Preferred UI/user language hint")


class FollowUpsResponse(BaseModel):
    """Three follow-up suggestion chips returned by TITLE_MODEL."""
    suggestions: List[str] = Field(default_factory=list, description="Up to 3 follow-up prompts")


class AuthRegisterRequest(BaseModel):
    """Anonymous device registration request."""
    device_id: Optional[str] = Field(
        default=None, max_length=128, description="Client hardware UUID or generated identifier"
    )

    @field_validator("device_id")
    @classmethod
    def _validate_device_id(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = v.strip()
        if not cleaned:
            return None
        if any(ch.isspace() or ord(ch) < 32 for ch in cleaned):
            raise ValueError("device_id contains invalid control or whitespace characters")
        return cleaned


class AuthRegisterResponse(BaseModel):
    """Anonymous device token response."""
    token: str = Field(..., description="Short-lived signed JWT bearer token")
    device_id: str = Field(..., description="Assigned device identifier")
    expires_in_minutes: int = Field(..., description="Token lifespan in minutes")


class HealthResponse(BaseModel):
    """Service health and telemetry response."""
    status: str = Field(default="ok", description="Server status")
    provider: str = Field(..., description="Configured LLM provider")
    chat_model: str = Field(..., description="Configured or verified active chat model")
    available_models: List[str] = Field(
        default_factory=list,
        description="Configured models confirmed present by Gemini models.list()",
    )
    key_present: bool = Field(
        default=False,
        description="Whether a valid, non-placeholder API key is configured for the active provider",
    )
    chat_mode: Literal["live", "degraded"] = Field(
        default="degraded",
        description="'live' when active key and verified model are available; otherwise 'degraded'",
    )
    version: str = Field(default="1.0.0", description="HiTech Backend API version")


class SetApiKeyRequest(BaseModel):
    """Payload to configure or update GEMINI_API_KEY."""
    api_key: str = Field(..., min_length=1, max_length=512, description="User Gemini API key from AI Studio")


class KeyStatusResponse(BaseModel):
    """Status indicating whether a real API key is active."""
    has_key: bool = Field(..., description="Whether a valid, non-placeholder API key is active")
    provider: str = Field(..., description="Active LLM provider")
    chat_model: str = Field(..., description="Active model name")


class SignalItemSchema(BaseModel):
    """Normalized intelligence signal item aggregated from RSS feeds."""
    id: str
    category: Literal["Business", "Finance", "Technology"]
    headline: str
    summary: str
    source: str
    url: str
    impact: str
    impactLevel: Literal["High", "Medium", "Low"]
    impactScore: float
    confidencePercent: int
    trendPoints: List[float]
    timeAgo: str
    readDuration: str
    publishedAt: Optional[str] = None


class SignalsResponse(BaseModel):
    """Response payload for GET /signals RSS feed endpoint."""
    status: str = "ok"
    timestamp: float
    cached: bool = False
    cache_ttl_seconds: int
    feeds_total: int
    feeds_succeeded: int
    failed_feeds: List[str] = Field(default_factory=list)
    signals: List[SignalItemSchema]


class LatestReleasedSchema(BaseModel):
    """Latest official US release published by FRED."""
    value: str
    period: str


class EconomicEventSchema(BaseModel):
    """Normalized live economic calendar event."""
    id: str
    title: str
    currency: str
    impact: Literal["High", "Medium", "Low", "Holiday"]
    utcDatetime: str
    istDatetime: str
    forecast: Optional[str] = None
    previous: Optional[str] = None
    actual: Optional[str] = None
    status: Literal["upcoming", "live", "released"]
    minutesToEvent: int
    category: Optional[str] = None
    latestReleased: Optional[LatestReleasedSchema] = None


class EconomicCalendarResponse(BaseModel):
    """Response payload for GET /v1/market/economic-calendar."""
    status: Literal["ok", "error"] = "ok"
    timestamp: float
    events: List[EconomicEventSchema] = Field(default_factory=list)
    stale: bool = False
    fetchedAt: Optional[str] = None
    error: Optional[str] = None


class MarketQuoteSchema(BaseModel):
    """Normalized market quote from Yahoo Finance or Binance."""
    symbol: str
    ticker: str
    name: str
    price: float
    displayPrice: str
    change: float
    changePercent: float
    dayHigh: Optional[float] = None
    dayLow: Optional[float] = None
    asOf: str
    source: str
    marketState: Literal["open", "closed", "pre", "post"]


class MarketSnapshotResponse(BaseModel):
    """Response payload for GET /v1/market/snapshot."""
    status: Literal["ok", "error"] = "ok"
    timestamp: float
    asOf: str
    quotes: List[MarketQuoteSchema] = Field(default_factory=list)
    missingSymbols: List[str] = Field(default_factory=list)
    mood: Literal["risk-on", "risk-off", "mixed"]
    reasons: List[str] = Field(default_factory=list)


class MarketBriefResponse(BaseModel):
    """Response payload for GET /v1/market/brief."""
    status: Literal["ok", "error"] = "ok"
    timestamp: float
    asOf: str
    cached: bool = False
    cacheTtlSeconds: int = 600
    mood: Literal["risk-on", "risk-off", "mixed"]
    lines: List[str] = Field(default_factory=list)
    footer: str
    brief: str
    eventsUsed: List[EconomicEventSchema] = Field(default_factory=list)
    missingData: List[str] = Field(default_factory=list)
    error: Optional[str] = None


# ==============================================================================
# Image Studio Models
# ==============================================================================

AllowedAspectRatio = Literal["1:1", "16:9", "9:16", "4:5"]


class ImageGenerateRequest(BaseModel):
    """Payload for text-to-image generation."""
    prompt: str = Field(..., min_length=1, max_length=2048, description="User's creative image prompt")
    style: str = Field(default="photoreal", min_length=1, max_length=64, description="Preset visual style")
    aspect: AllowedAspectRatio = Field(default="1:1", description="Aspect ratio preset: 1:1, 16:9, 9:16, 4:5")
    seed: Optional[int] = Field(default=None, ge=0, le=2147483647, description="Optional seed for reproducible generation")
    negative_prompt: Optional[str] = Field(default=None, max_length=1024, description="Optional negative prompt tags")
    magic_prompt: bool = Field(default=True, description="Whether to run LLM Magic Prompt enhancement & translation")
    variants: int = Field(default=1, ge=1, le=4, description="Number of image variants to generate (1-4)")

    @field_validator("prompt", "style")
    @classmethod
    def _validate_non_blank(cls, v: str, info) -> str:
        return _require_non_blank(v, info.field_name)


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
    cached: bool = Field(default=False, description="True if served from prompt+style+aspect+seed cache")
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
    style: str = Field(default="photoreal", min_length=1, max_length=64)
    aspect: AllowedAspectRatio = Field(default="1:1")

    @field_validator("prompt", "style")
    @classmethod
    def _validate_non_blank(cls, v: str, info) -> str:
        return _require_non_blank(v, info.field_name)


class MagicPromptResponse(BaseModel):
    """Magic prompt enhancement output."""
    original_prompt: str
    detected_language: str
    translated_subject: str
    enhanced_prompt: str
    negative_prompt: str


class IntentRouteRequest(BaseModel):
    """Payload to route user intent."""
    prompt: str = Field(..., min_length=1, max_length=2048)
    has_image: bool = Field(default=False)
    has_previous_image: bool = Field(default=False)

    @field_validator("prompt")
    @classmethod
    def _validate_non_blank(cls, v: str) -> str:
        return _require_non_blank(v, "prompt")


class IntentRouteResponse(BaseModel):
    """Result of intent classification."""
    intent: Literal["GENERATE_NEW", "EDIT_UPLOADED", "CONTINUE_EDIT"]
    explanation: str
    refined_instruction: str
    edit_supported: bool
