import json, roster
PRE=("A sticker-art source sheet: 10 separate collectible illustrations arranged in exactly 2 rows of 5 on a perfectly flat, uniform, pure chroma-key green (#00FF00) background with no gradient and no vignette. "
"Ultra-realistic photorealistic render, razor-sharp detail, accurate real-world proportions, real material textures, cinematic dramatic lighting. "
"Every subject is shown in an aggressive, dynamic, powerful pose or dramatic low three-quarter angle with a strong sense of motion and force. "
"Every subject is an isolated cutout floating in empty green space: no ground, no water surface, no road, no dust cloud, no planets or stars, no scenery, no shadows on the background. "
"Every subject is completely visible and kept well inside the frame with a clear margin from the sheet edges, evenly spaced, with wide empty green gaps between them; none touch, overlap or are cropped. "
"No white outline, no border, no frame, no drop shadow, no numbers, no labels, no watermark. Subjects in reading order (top row left to right, then bottom row left to right): ")
def prompt(sheet):
    return PRE+" ".join(f"{i+1}) {it[3]}." for i,it in enumerate(sheet[4]))
if __name__=='__main__':
    out=[{'idx':n,'col':s[0],'prompt':prompt(s)} for n,s in enumerate(roster.SHEETS)]
    json.dump(out,open('prompts.json','w'),ensure_ascii=False,indent=1)
    print(out[8]['prompt'])
