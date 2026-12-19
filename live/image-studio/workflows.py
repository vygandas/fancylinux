"""Small ComfyUI API graphs shared by the CLI and the importable examples."""

import json
from pathlib import Path


def workflow(model, prompt="", seed=42, width=1280, height=720, image=None):
    nodes = {}

    def add(name, kind, **inputs):
        nodes[name] = {"class_type": kind, "inputs": inputs}
        return [name, 0]

    if image:
        src = add("10", "LoadImage", image=image)
    if model == "upscale":
        weights = add("11", "UpscaleModelLoader", model_name="RealESRGAN_x2plus.pth")
        result = add("12", "ImageUpscaleWithModel", upscale_model=weights, image=src)
    else:
        unet, encoder, clip_type, decoder = {
            "flux": ("flux-2-klein-4b", "qwen_3_4b", "flux2", "flux2-vae"),
            "z": ("z_image_turbo_int8_convrot", "qwen_3_4b", "lumina2", "ae"),
            "qwen": (
                "qwen_image_2.1_turbo_int8_convrot",
                "qwen3vl_8b_int8_convrot",
                "qwen_image",
                "qwen_image_2.1_vae_bf16",
            ),
        }[model]
        network = add(
            "1", "UNETLoader", unet_name=unet + ".safetensors", weight_dtype="default"
        )
        clip = add(
            "2",
            "CLIPLoader",
            clip_name=encoder + ".safetensors",
            type=clip_type,
            device="default",
        )
        vae = add("3", "VAELoader", vae_name=decoder + ".safetensors")
        if model == "qwen":
            pos = add(
                "4",
                "TextEncodeQwenImage21",
                clip=clip,
                prompt=prompt,
                negative_prompt="",
                resolution=1024,
                vae=vae,
            )
            neg = ["4", 1]
            latent_type = "EmptyLatentImage"
        else:
            pos = add("4", "CLIPTextEncode", clip=clip, text=prompt)
            neg = add("5", "ConditioningZeroOut", conditioning=pos)
            latent_type = (
                "EmptyFlux2LatentImage" if model == "flux" else "EmptySD3LatentImage"
            )
        if image:
            reference = add("11", "VAEEncode", pixels=src, vae=vae)
            pos = add("12", "ReferenceLatent", conditioning=pos, latent=reference)
            neg = add("13", "ReferenceLatent", conditioning=neg, latent=reference)
        latent = add("6", latent_type, width=width, height=height, batch_size=1)
        if model == "z":
            shifted = add("7", "ModelSamplingAuraFlow", model=network, shift=3.0)
            samples = add(
                "8",
                "KSampler",
                model=shifted,
                positive=pos,
                negative=neg,
                latent_image=latent,
                seed=seed,
                steps=8,
                cfg=1.0,
                sampler_name="res_multistep",
                scheduler="simple",
                denoise=1.0,
            )
        else:
            if model == "flux":
                schedule = add(
                    "7", "Flux2Scheduler", steps=4, width=width, height=height
                )
            else:
                schedule = add(
                    "7",
                    "ManualSigmas",
                    sigmas="1, 0.978453, 0.95418, 0.926626, 0.89508, 0.845148, 0.704534, 0.414568, 0",
                )
            guider = add(
                "14", "CFGGuider", model=network, positive=pos, negative=neg, cfg=1.0
            )
            sampler = add("15", "KSamplerSelect", sampler_name="euler")
            noise = add("16", "RandomNoise", noise_seed=seed)
            samples = add(
                "8",
                "SamplerCustomAdvanced",
                noise=noise,
                guider=guider,
                sampler=sampler,
                sigmas=schedule,
                latent_image=latent,
            )
        result = add("9", "VAEDecode", samples=samples, vae=vae)
    add("20", "SaveImage", images=result, filename_prefix="FancyLinux/" + model)
    return nodes


if __name__ == "__main__":
    folder = Path(__file__).parent / "workflows"
    folder.mkdir(exist_ok=True)
    for name in ("flux", "z", "edit", "upscale", "qwen"):
        prompt = "Cinematic emerald mountains on the right, dark misty sky on the left, no words"
        if name == "edit":
            prompt = (
                "Change the lighting to warm sunset, preserve the subject and framing"
            )
        if name == "qwen":
            prompt = "An RGBA image with transparency. An emerald gemstone sticker on a transparent background."
        graph = workflow(
            "flux" if name == "edit" else name,
            prompt,
            image="example.png" if name in ("edit", "upscale") else None,
        )
        (folder / (name + ".json")).write_text(json.dumps(graph, indent=2) + "\n")
