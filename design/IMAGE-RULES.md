# Image rules: no drift, high-end only

Paste the LOCK block at the top of every image prompt, in any tool. Then add the scene. Do not shorten it.

## Which tool (8 Dec 2026)

- **People and photo-real scenes: Gemini image (Nano Banana).** It gave the best skin, light and a consistent face across two shots today. On KD's current free Gemini account it returns **1344×756** (about 1.3K, not 4K). An earlier Gemini image in Downloads was 2816×1536, so a higher tier or model setting gives more pixels. Not verified which setting did it.
- **Text inside the image (posters with words baked in): ChatGPT image.** It spells words more reliably. We do not need this: we put text on top in HTML so it is always sharp and exact.
- **Google Flow: video (Veo), not stills.** Use it later to turn the approved photo into a 5-second moving clip for TikTok/Reels.
- **4K:** Facebook, WhatsApp and TikTok shrink every image to 1080–2048 px. 1080 sharp beats a blurry "4K" upscale. True 4K needs a paid image tier or an upscaler (Upscayl/Real-ESRGAN, free, needs KD's OK to install).

## LOCK block (copy this)

```
LOCK — follow every line, do not reinterpret:
1. Output: one photorealistic photograph. Not illustration, not 3D, not CGI, not painting.
2. Camera: full-frame DSLR, 85mm lens, f/2, eye-level, natural window light, Kodak Portra colour.
3. Skin: real texture, visible pores, natural tone. No smoothing, no plastic or waxy skin, no glow.
4. Hands and face: anatomically correct, five fingers per hand, symmetrical eyes looking into the lens.
5. People: Black South African, believable everyday clothes, no fashion styling, no jewellery overload.
6. Place: a real South African home (face-brick, burglar bars or steel window frames, simple furniture). Not a luxury loft, not an office stock set.
7. Composition: [subject position, e.g. RIGHT third]. The [LEFT half / TOP 40%] is plain, softly blurred wall for text. Nothing in that area.
8. Banned: any text, letters, numbers, logos, watermarks, screens showing content, brand names, extra people, extra limbs, duplicate objects.
9. Aspect ratio: [16:9 | 9:16 | 1:1]. Highest resolution available.
10. If any line cannot be met, say which one instead of changing it.
```

## Keeping the same person (follow-up shots)

Generate the first image, then in the SAME chat write:
"Same woman, same face, same clothes, same room and light. Change only: [framing / pose]. Keep every LOCK rule."
Never start a new chat for a variant: the face changes.

## Check before using (binary, one 0 = regenerate)

| Check | Pass |
|---|---|
| Looks like a photo at 100% zoom | 1/0 |
| Hands: 5 fingers, nothing melted | 1/0 |
| Eyes: both looking at the lens, same size | 1/0 |
| No text, logos or screen content anywhere | 1/0 |
| Text area is empty and calm | 1/0 |
| Same face as the approved shot (variants) | 1/0 |
| Size at least 1080 on the short side after crop | 1/0 |

## Copy on top (human, no hype)

- Name the pain first, the want second: "Sending CVs and hearing nothing back?" then the question.
- Never imply the person in the photo got a job or earns dollars. She is a model, not a testimonial.
- One button, one action: "Take the free score →".
