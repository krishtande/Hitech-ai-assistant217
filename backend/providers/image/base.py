from abc import ABC, abstractmethod
from dataclasses import dataclass
from typing import Optional, List, Dict, Any


@dataclass
class ImageResult:
    """Represents a generated or edited image result."""
    image_bytes: bytes
    mime_type: str
    seed: int
    provider: str
    model: str
    final_prompt: str
    negative_prompt: str = ""
    is_mock: bool = False
    metadata: Optional[Dict[str, Any]] = None


class BaseImageProvider(ABC):
    """Abstract base class for all AI image providers."""

    name: str = "base"
    supports_generate: bool = True
    supports_edit: bool = False
    supports_describe: bool = False

    @abstractmethod
    async def generate(
        self,
        prompt: str,
        style: str = "photorealistic",
        aspect: str = "1:1",
        seed: Optional[int] = None,
        negative_prompt: Optional[str] = None,
        width: int = 1024,
        height: int = 1024,
    ) -> ImageResult:
        """Generate an image from text prompt."""
        pass

    async def edit(
        self,
        image_bytes: bytes,
        instruction: str,
        mask_bytes: Optional[bytes] = None,
        seed: Optional[int] = None,
    ) -> ImageResult:
        """Edit an existing image based on text instruction."""
        raise NotImplementedError(f"Provider '{self.name}' does not support image editing.")

    async def describe(self, image_bytes: bytes) -> Dict[str, Any]:
        """Describe image contents and return prompt suggestions."""
        raise NotImplementedError(f"Provider '{self.name}' does not support image description.")
