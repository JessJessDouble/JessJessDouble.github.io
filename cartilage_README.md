# Quantifying Cartilage Cell Death from Confocal Images (MATLAB)

Class project for BME 221 (Biomedical Computation and Statistics), using course-provided images of mouse
cartilage after a 1 mJ impact. Live cells fluoresce green (calcein-AM); dead cells red (propidium iodide).

## What I did
- Built maximum intensity projections from 3D confocal stacks
- Outlined injury regions and removed live-cell pixels using Otsu thresholding
- Tried an automatic red/green ratio method
- Compared paired samples (n = 6) with a paired t-test

## Result
**Provided data set (n = 6 pairs):** mean injury area was higher with Yoda2, 64,980 vs. 41,609 µm²
(paired t-test, t(5) = 7.57, p = 0.0006; 95% CI of the difference 15,439 to 31,304 µm²).

**Manual vs. automatic outlines (one image pair):**

| Sample | Manual (µm²) | Automatic (µm²) | Dice |
|---|---|---|---|
| Yoda2 | 70,151 | 53,496 | 0.86 |
| Control | 28,701 | 24,511 | 0.90 |

## Figures
![Yoda2 injury outlines](Yoda2_overlay.png)
![Control injury outlines](Control_overlay.png)
![Paired comparison](paired_plot.png)

White is the manual outline; yellow is the automatic one.

## Limitations
Manual outlines are subjective, projections lose depth information, and thresholds affect the area.
The statistics use a provided data set, not areas measured by this code.
