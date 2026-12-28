# Portail - Evaluation Criteria

Score each criterion 0-2 points after generating a dashboard. Maximum score: 14.

## Criteria

### 1. Completeness (0-2)
- **0**: Services missing or URLs incorrect
- **1**: All services present but some details wrong (missing descriptions, wrong grouping, groups added that the config does not have)
- **2**: All services present with correct URLs, descriptions, and grouping matching config

**How to check**: Compare every entry in `config/services.yaml` against the generated HTML. Every `name` and `url` must appear.

### 2. HTML Validity (0-2)
- **0**: Broken structure, unclosed tags, missing doctype
- **1**: Valid structure with minor issues (missing meta tags, inconsistent nesting)
- **2**: Clean HTML5: doctype, charset, viewport meta, semantic elements, all tags closed

**How to check**: Read the HTML and verify doctype, `<html>`, `<head>`, `<body>` structure. Check that all opened tags are closed.

### 3. Accessibility (0-2)
- **0**: No contrast consideration, no alt text, no semantic HTML
- **1**: Reasonable contrast but not verified, some semantic elements
- **2**: Computed contrast ratios meet WCAG 4.5:1 for body text, alt text on images, semantic HTML (nav, main, section), link text is descriptive

**How to check**: Calculate contrast ratio from the CSS color values (text lightness vs background lightness). Verify `<img>` tags have `alt` attributes. Check for semantic elements.

### 4. Responsiveness (0-2)
- **0**: Fixed layout, no media queries
- **1**: Has media queries but incomplete (e.g., only handles desktop and mobile, not tablet)
- **2**: Full responsive grid with breakpoints for mobile, tablet, desktop, and wide screens

**How to check**: Search the CSS for `@media` queries. Verify breakpoints exist for at least 3 screen widths.

### 5. Visual Consistency (0-2)
- **0**: Inconsistent card sizes, random spacing, mixed styles
- **1**: Mostly consistent but some irregularities (e.g., cards with different padding, mixed icon sizes)
- **2**: Uniform card dimensions, consistent spacing/gap values, consistent icon sizing, coherent color palette

**How to check**: Verify that CSS uses consistent values for card padding, gap, icon width/height. Check that color values form a coherent palette derived from the accent color.

### 6. Icon Coverage (0-2)
- **0**: No icons, or broken icon references
- **1**: Some services have icons, others use fallback letter avatars
- **2**: All services have appropriate icons (exact match, semantic match, or well-styled letter avatar) with no broken images

**How to check**: Count services with `<img>` icons vs letter avatars. Verify no broken image references. **This criterion cannot score 2 without passing visual verification (criterion 7)** -- a CDN URL that returns 403/404 is a broken icon even if the `<img>` tag looks correct in source.

### 7. Visual Verification (0-2)
- **0**: No screenshot taken, or screenshot could not be captured
- **1**: Screenshot taken but any question below is answered "no" -- or the page was checked in text only because you cannot view images
- **2**: Screenshot viewed, and every question below is answered "yes"

**How to check**: Run `tools/screenshot.sh` against the running container. Read the screenshot image and answer each question on its own -- do not score from a general impression:

1. Can you see and recognize the icon on **every** card? (A dark icon on a dark card loads without error and is still invisible -- that is a "no".)
2. Is the page title fully inside the viewport, with nothing clipped at any edge?
3. Is at least the first row of services visible without scrolling?
4. Are the search box and any buttons inside it clear of each other?
5. Are the cards aligned, with no text truncated or overflowing?
6. Does the grouping on screen match the config exactly -- same groups, same order, none added?

A "no" is a defect to fix, not a note to file. Fix it, relaunch, re-screenshot, then score.

This is the only criterion that catches rendering problems invisible in source analysis. Most dashboards that score 14 on the first pass have not been looked at closely enough.

## Scoring

| Score | Assessment |
|-------|-----------|
| 13-14 | Excellent - ship it |
| 10-12 | Good - minor fixes recommended |
| 6-9   | Fair - needs improvement before presenting |
| 0-5   | Poor - significant rework needed |

## Recording Results

After scoring, report the total and any criteria that scored below 2. If the total is below 10, fix the weakest areas and re-evaluate before presenting to the user.

If the user provides a rating (1-5), record it in `meta/feedback.md` with the date and any comments.
