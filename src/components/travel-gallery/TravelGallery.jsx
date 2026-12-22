import { IconButton, useBreakpointValue, useMediaQuery } from "@chakra-ui/react";
import { useLayoutEffect, useRef, useState } from "react";
import { FiChevronDown, FiChevronUp } from "react-icons/fi";
import PhotoDetailOverlay from "../gallery/PhotoDetailOverlay";
import "./travelGallery.css";

const clamp = (value, min, max) => Math.min(max, Math.max(min, value));
const wrap = (value, length) => ((value % length) + length) % length;
const smoothStep = (value) => {
  const t = clamp(value, 0, 1);
  return t * t * (3 - 2 * t);
};
const SCROLL_CYCLES = 11;
const VISIBLE_AHEAD = 4;
const SCROLL_RESPONSE_MS = 140;
const VIEWER_OPEN = { duration: 0.68, ease: [0.42, 0, 0.25, 1] };
const VIEWER_CLOSE = { duration: 0.58, ease: [0.42, 0, 0.58, 1] };
const SOFT_VIEWER_MOTION = {
  initial: "rest",
  animate: "open",
  exit: "close",
  variants: {
    rest: { opacity: 0, scale: 0.98 },
    open: { opacity: 1, scale: 1, transition: VIEWER_OPEN },
    close: { opacity: 0, scale: 0.98, transition: VIEWER_CLOSE },
  },
};
const SOFT_BACKDROP_MOTION = {
  initial: "rest",
  animate: "open",
  exit: "close",
  variants: {
    rest: { opacity: 0 },
    open: { opacity: 1, transition: VIEWER_OPEN },
    close: { opacity: 0, transition: VIEWER_CLOSE },
  },
};

export default function TravelGallery({ collection, photos }) {
  const columns = useBreakpointValue({ base: 1, md: 2, xl: 3 }) ?? 1;
  const [reduceMotion] = useMediaQuery("(prefers-reduced-motion: reduce)");
  const scroller = useRef(null);
  const track = useRef(null);
  const stage = useRef(null);
  const step = useRef(0);
  const [activeSlot, setActiveSlot] = useState(0);
  const [selectedId, setSelectedId] = useState(null);
  const [viewerOpen, setViewerOpen] = useState(false);
  const layers = [];
  for (let index = 0; index < photos.length; index += columns) {
    layers.push(photos.slice(index, index + columns));
  }
  const layerCount = layers.length;
  const looping = layerCount > 1 && !reduceMotion;
  const copies = looping ? Math.ceil((VISIBLE_AHEAD + 3) / layerCount) : 1;
  const slots = Array.from({ length: copies }, () => layers).flat();
  const slotCount = slots.length;
  const currentSlot = looping ? wrap(activeSlot, slotCount) : 0;
  const scrollSteps = looping ? layerCount * SCROLL_CYCLES : 0;
  const selectedIndex = photos.findIndex((photo) => photo.id === selectedId);

  useLayoutEffect(() => {
    if (!looping) return;
    const scrollElement = scroller.current;
    const elements = stage.current.querySelectorAll(".travel-layer");
    let frame = 0;
    let target = 0;
    let position = 0;
    let velocity = 0;
    let lastTime = 0;
    let origin = 0;
    let front = 0;

    const paint = () => {
      const nextFront = wrap(Math.round(position), slotCount);
      if (nextFront !== front) {
        front = nextFront;
        setActiveSlot(front);
      }

      // Recycle a slot only after it has moved out of sight. Small collections
      // need extra slots so the same photo can appear deeper in the stack.
      elements.forEach((element, index) => {
        const depth = wrap(index - position + 2, slotCount) - 2;
        const tilt = 27 * smoothStep(depth) - 86 * smoothStep(-depth);
        element.style.setProperty("--depth", `${-depth * 230}px`);
        element.style.setProperty("--tilt", `${tilt}deg`);
        element.style.setProperty("--shade", clamp(1 - depth * 0.19, 0.43, 1));
        element.style.opacity = smoothStep(1.7 + depth) * smoothStep(VISIBLE_AHEAD - depth);
        element.style.visibility = depth < -1.7 || depth >= VISIBLE_AHEAD ? "hidden" : "visible";
        element.style.zIndex = Math.ceil(8 - depth);
      });
    };

    const draw = (time) => {
      const elapsed = lastTime ? Math.min(time - lastTime, 50) : 16;
      lastTime = time;
      // Critical damping carries velocity across scroll events and eases both
      // the start and the stop without a bounce at the target.
      const displacement = position - target;
      const decay = Math.exp(-elapsed / SCROLL_RESPONSE_MS);
      const slope = velocity + displacement / SCROLL_RESPONSE_MS;
      position = target + (displacement + slope * elapsed) * decay;
      velocity = (velocity - slope * elapsed / SCROLL_RESPONSE_MS) * decay;
      if (Math.abs(target - position) > 0.001 || Math.abs(velocity) * SCROLL_RESPONSE_MS > 0.001) {
        frame = requestAnimationFrame(draw);
      } else {
        position = target;
        velocity = 0;
        frame = 0;
        lastTime = 0;
      }
      paint();
    };

    const onScroll = () => {
      const rawPosition = scrollElement.scrollTop / step.current;
      target = rawPosition - origin;
      // Leave several turns of native scrolling in either direction. Near
      // the edges, move the scrollbar back by whole cycles and keep the same
      // visual target, so the viewer never sees the scrollbar reset.
      if (rawPosition < layerCount || rawPosition > scrollSteps - layerCount) {
        const cycles = Math.trunc((scrollSteps / 2 - rawPosition) / layerCount);
        scrollElement.scrollTop += cycles * layerCount * step.current;
        origin = scrollElement.scrollTop / step.current - target;
      }
      if (!frame) frame = requestAnimationFrame(draw);
    };

    const resize = () => {
      step.current = (track.current.scrollHeight - scrollElement.clientHeight) / scrollSteps;
      const middle = layerCount * Math.floor(SCROLL_CYCLES / 2);
      scrollElement.scrollTop = (middle + wrap(target, layerCount)) * step.current;
      origin = scrollElement.scrollTop / step.current - target;
      paint();
    };

    setActiveSlot(0);
    resize();
    scrollElement.addEventListener("scroll", onScroll, { passive: true });
    const observer = new ResizeObserver(resize);
    observer.observe(scrollElement);
    return () => {
      cancelAnimationFrame(frame);
      scrollElement.removeEventListener("scroll", onScroll);
      observer.disconnect();
    };
  }, [looping, layerCount, scrollSteps, slotCount]);

  const goToLayer = (offset) => {
    const distance = step.current;
    scroller.current.scrollBy({ top: offset * distance, behavior: "smooth" });
  };

  const selectByOffset = (offset) => {
    setSelectedId(photos[(selectedIndex + offset + photos.length) % photos.length].id);
  };

  return (
    <section className="travel-gallery" aria-labelledby="travel-title" style={{ "--steps": scrollSteps, "--columns": columns }}>
      <div className="travel-scroll" data-looping={looping} ref={scroller} tabIndex={looping ? 0 : undefined}>
        <div className="travel-track" ref={track}>
          <div className="travel-stage" ref={stage}>
            <header className="travel-header">
              <h1 id="travel-title">{collection.title}</h1>
            </header>

            {!photos.length && <p className="travel-empty">No photographs yet.</p>}

            <div className="travel-stacks">
              {slots.map((layer, index) => (
                <div key={index} className="travel-layer" data-layer={index} data-current={index === currentSlot} aria-hidden={looping && index !== currentSlot ? true : undefined}>
                  {layer.map((photo) => (
                    <figure key={photo.id} className="travel-print">
                      <button
                        type="button"
                        className="travel-photo"
                        onClick={() => {
                          setSelectedId(photo.id);
                          setViewerOpen(true);
                        }}
                        aria-label={`Open ${photo.title}`}
                        tabIndex={!looping || index === currentSlot ? 0 : -1}
                      >
                        <img src={photo.src} alt={photo.altText || photo.title} loading={index < 3 ? "eager" : "lazy"} decoding="async" />
                      </button>
                      <figcaption className="travel-caption">
                        <span>{photo.title}</span>
                        {(photo.location || photo.year) && <small>{[photo.location, photo.year].filter(Boolean).join(" / ")}</small>}
                      </figcaption>
                    </figure>
                  ))}
                </div>
              ))}
            </div>

            {looping && (
              <nav className="travel-controls" aria-label="Travel gallery navigation">
                <IconButton aria-label="Previous prints" title="Previous prints" icon={<FiChevronUp />} size="sm" variant="outline" color="white" borderColor="whiteAlpha.500" _hover={{ bg: "whiteAlpha.200" }} onClick={() => goToLayer(-1)} />
                <IconButton aria-label="Next prints" title="Next prints" icon={<FiChevronDown />} size="sm" variant="outline" color="white" borderColor="whiteAlpha.500" _hover={{ bg: "whiteAlpha.200" }} onClick={() => goToLayer(1)} />
              </nav>
            )}
          </div>
        </div>
      </div>

      <PhotoDetailOverlay
        isOpen={viewerOpen && selectedIndex >= 0}
        photo={photos[selectedIndex]}
        onClose={() => setViewerOpen(false)}
        onNext={() => selectByOffset(1)}
        onPrevious={() => selectByOffset(-1)}
        showNavigation={photos.length > 1}
        motionPreset={reduceMotion ? "none" : undefined}
        contentMotion={reduceMotion ? undefined : SOFT_VIEWER_MOTION}
        overlayMotion={reduceMotion ? undefined : SOFT_BACKDROP_MOTION}
        closeOnImageClick
      />
    </section>
  );
}
