const canvas = document.querySelector("canvas");
const context = canvas.getContext("2d");
const width = canvas.width = innerWidth * devicePixelRatio;
const height = canvas.height = innerHeight * devicePixelRatio;
const dark = matchMedia("(prefers-color-scheme: dark)").matches;

const look = dark
  ? { ground: [29, 29, 31], shadow: [11, 11, 14], highlight: [74, 74, 80], strength: 0.62 }
  : { ground: [255, 255, 255], shadow: [205, 205, 212], highlight: [255, 255, 255], strength: 0.6 };
const reach = Math.max(width, height) * 0.56;
const spacing = Math.min(height, width * 0.62) * 0.26;
const centre = { x: width / 2, y: height * 0.42 };

const elevation = (x, y) => {
  const dx = x - centre.x;
  const dy = y - centre.y;
  const angle = Math.atan2(dy, dx);
  const wobble = 1 + 0.04 * Math.sin(3 * angle + 0.7) + 0.02 * Math.sin(5 * angle - 1.1);
  return Math.sin(Math.hypot(dx, dy) * wobble / spacing * Math.PI * 2);
};

const image = context.createImageData(width, height);
for (let y = 0; y < height; y++) {
  for (let x = 0; x < width; x++) {
    const slope = (elevation(x + 1, y) - elevation(x - 1, y)) * 0.4 + (elevation(x, y + 1) - elevation(x, y - 1)) * 0.75;
    const light = slope * spacing / (Math.PI * 4);
    const distance = Math.hypot(x - centre.x, y - centre.y) / reach;
    const fade = Math.max(0, 1 - distance) ** 0.8;
    const amount = Math.min(1, Math.abs(light)) * look.strength * fade;
    const target = light < 0 ? look.shadow : look.highlight;
    const offset = (y * width + x) * 4;
    const grain = Math.random() - 0.5;
    for (let channel = 0; channel < 3; channel++) {
      image.data[offset + channel] = look.ground[channel] + (target[channel] - look.ground[channel]) * amount + grain;
    }
    image.data[offset + 3] = 255;
  }
}
context.putImageData(image, 0, 0);
