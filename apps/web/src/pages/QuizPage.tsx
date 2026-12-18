import { useCallback, useEffect, useRef, useState, type CSSProperties, type ReactNode } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import {
  ArrowLeft,
  ArrowRight,
  Calendar,
  Check,
  CheckCircle2,
  Coffee,
  Crown,
  Heart,
  RotateCcw,
  Share2,
  Sparkles,
  Sun,
  X,
} from 'lucide-react';
import Logo from '../components/Logo';
import QuizBackground, { type QuizPulse } from '../components/QuizBackground';
import { backend } from '../lib/backend';
import {
  DETAIL_META,
  FINISH_META,
  LENGTH_META,
  OCCASION_META,
  PALETTE_META,
  QUIZ_ORDER,
  SHAPE_META,
  TYPE_OPTIONS,
  matchLabel,
  recommend,
  suggestedServiceFor,
} from '../lib/recommendation';
import type { PaletteKey, QuizAnswers, QuizQuestionKey, Recommendation, ShapeKey } from '../lib/types';

const BG_PALETTES: string[][] = [
  ['#ff3ea5', '#9a6bff', '#3fe0ff', '#ffb86b'],
  ['#ff5fa2', '#ff9e7a', '#ffd36e', '#b07bff'],
  ['#ff3ea5', '#d12a8f', '#5aa7ff', '#9a6bff'],
  ['#37e0ff', '#39d9b2', '#ffd36e', '#ff8f6b'],
  ['#b78cff', '#ff7fbf', '#6ee7ff', '#ffe08a'],
  ['#ffd36e', '#ff7a59', '#ff3ea5', '#9a6bff'],
];

const VALUE_SETS: Record<QuizQuestionKey, readonly string[]> = {
  type: ['hands', 'feet', 'both'],
  occasion: ['daily', 'date', 'bride', 'vacation'],
  length: ['short', 'medium', 'long'],
  shape: ['almond', 'coffin', 'square', 'oval'],
  palette: ['aurora', 'berry', 'nude', 'tropics', 'noir'],
  finish: ['gloss', 'chrome', 'glitter', 'french'],
  detail: ['minimal', 'delicate', 'maximal'],
};

interface QuizOption {
  id: string;
  label: string;
  hint: string;
  glow: string;
  bgPalette: number;
  colors?: string[];
  icon?: 'coffee' | 'heart' | 'crown' | 'sun';
}

interface StepConfig {
  key: QuizQuestionKey;
  kicker: string;
  title: ReactNode;
  subtitle: string;
  columns: 3 | 4 | 5;
  options: QuizOption[];
}

const STEPS: StepConfig[] = [
  {
    key: 'type',
    kicker: 'Manos, pies o ambos',
    title: (
      <>
        ¿Qué vamos a consentir <em>hoy</em>?
      </>
    ),
    subtitle: 'Elige lo que quieres consentir; adaptaremos largo, color y arte.',
    columns: 3,
    options: TYPE_OPTIONS.map((option) => {
      const bg = option.id === 'hands' ? 4 : option.id === 'feet' ? 3 : 0;
      return {
        id: option.id,
        label: option.label,
        hint: option.hint,
        bgPalette: bg,
        glow: BG_PALETTES[bg][1],
      };
    }),
  },
  {
    key: 'occasion',
    kicker: 'La ocasión',
    title: (
      <>
        ¿Para qué <em>ocasión</em> es?
      </>
    ),
    subtitle: 'El momento define la actitud de tu diseño.',
    columns: 4,
    options: [
      { id: 'daily', label: OCCASION_META.daily.name, hint: OCCASION_META.daily.hint, icon: 'coffee', bgPalette: 1, glow: '#ff9e7a' },
      { id: 'date', label: OCCASION_META.date.name, hint: OCCASION_META.date.hint, icon: 'heart', bgPalette: 0, glow: '#ff5fa2' },
      { id: 'bride', label: OCCASION_META.bride.name, hint: OCCASION_META.bride.hint, icon: 'crown', bgPalette: 4, glow: '#b78cff' },
      { id: 'vacation', label: OCCASION_META.vacation.name, hint: OCCASION_META.vacation.hint, icon: 'sun', bgPalette: 3, glow: '#37e0ff' },
    ],
  },
  {
    key: 'length',
    kicker: 'El largo',
    title: (
      <>
        ¿Qué <em>largo</em> te enamora?
      </>
    ),
    subtitle: 'Piensa en el largo con el que te sientes más tú.',
    columns: 3,
    options: [
      { id: 'short', label: LENGTH_META.short.name, hint: LENGTH_META.short.hint, bgPalette: 1, glow: '#ff9e7a' },
      { id: 'medium', label: LENGTH_META.medium.name, hint: LENGTH_META.medium.hint, bgPalette: 4, glow: '#ff7fbf' },
      { id: 'long', label: LENGTH_META.long.name, hint: LENGTH_META.long.hint, bgPalette: 5, glow: '#ffd36e' },
    ],
  },
  {
    key: 'shape',
    kicker: 'La forma',
    title: (
      <>
        ¿Qué <em>forma</em> le sienta mejor a tus uñas?
      </>
    ),
    subtitle: 'Cada forma tiene su propia personalidad.',
    columns: 4,
    options: [
      { id: 'almond', label: SHAPE_META.almond.name, hint: SHAPE_META.almond.hint, bgPalette: 4, glow: '#b78cff' },
      { id: 'coffin', label: SHAPE_META.coffin.name, hint: SHAPE_META.coffin.hint, bgPalette: 0, glow: '#ff3ea5' },
      { id: 'square', label: SHAPE_META.square.name, hint: SHAPE_META.square.hint, bgPalette: 1, glow: '#ffd36e' },
      { id: 'oval', label: SHAPE_META.oval.name, hint: SHAPE_META.oval.hint, bgPalette: 3, glow: '#37e0ff' },
    ],
  },
  {
    key: 'palette',
    kicker: 'La paleta',
    title: (
      <>
        ¿Cuál es <em>tu paleta</em>?
      </>
    ),
    subtitle: 'Elige la gama de colores con la que te sentirías más tú.',
    columns: 5,
    options: (Object.keys(PALETTE_META) as PaletteKey[]).map((id) => {
      const bg = id === 'aurora' ? 4 : id === 'berry' ? 2 : id === 'nude' ? 1 : id === 'tropics' ? 3 : 0;
      return {
        id,
        label: PALETTE_META[id].name,
        hint: PALETTE_META[id].hint,
        colors: PALETTE_META[id].colors,
        bgPalette: bg,
        glow: PALETTE_META[id].colors[1],
      };
    }),
  },
  {
    key: 'finish',
    kicker: 'El acabado',
    title: (
      <>
        ¿Qué <em>brillo</em> te hace suspirar?
      </>
    ),
    subtitle: 'Textura, reflejo y personalidad en cada detalle.',
    columns: 4,
    options: [
      { id: 'gloss', label: FINISH_META.gloss.name, hint: FINISH_META.gloss.hint, bgPalette: 1, glow: '#ff8fb8' },
      { id: 'chrome', label: FINISH_META.chrome.name, hint: FINISH_META.chrome.hint, bgPalette: 0, glow: '#c09cff' },
      { id: 'glitter', label: FINISH_META.glitter.name, hint: FINISH_META.glitter.hint, bgPalette: 5, glow: '#ffd36e' },
      { id: 'french', label: FINISH_META.french.name, hint: FINISH_META.french.hint, bgPalette: 4, glow: '#ffe5ef' },
    ],
  },
  {
    key: 'detail',
    kicker: 'El nivel de arte',
    title: (
      <>
        ¿Cuánto <em>arte</em> quieres lucir?
      </>
    ),
    subtitle: 'Tú pones la intensidad; nosotras el pincel.',
    columns: 3,
    options: [
      { id: 'minimal', label: DETAIL_META.minimal.name, hint: DETAIL_META.minimal.hint, bgPalette: 1, glow: '#ffd36e' },
      { id: 'delicate', label: DETAIL_META.delicate.name, hint: DETAIL_META.delicate.hint, bgPalette: 4, glow: '#ff7fbf' },
      { id: 'maximal', label: DETAIL_META.maximal.name, hint: DETAIL_META.maximal.hint, bgPalette: 5, glow: '#ff3ea5' },
    ],
  },
];

const ANALYSIS_MESSAGES = [
  'Leyendo tu paleta y tu ocasión…',
  'Cruzando forma, largo y acabado…',
  'Iluminando tu moodboard personal…',
];

function parseAnswerCode(raw: string | null): QuizAnswers | null {
  if (!raw) return null;
  const parts = raw.split('.');
  if (parts.length !== QUIZ_ORDER.length) return null;
  const result: Record<string, string> = {};
  for (let i = 0; i < QUIZ_ORDER.length; i++) {
    const key = QUIZ_ORDER[i];
    if (!VALUE_SETS[key].includes(parts[i])) return null;
    result[key] = parts[i];
  }
  return result as unknown as QuizAnswers;
}

function encodeAnswers(answers: QuizAnswers): string {
  return QUIZ_ORDER.map((key) => answers[key]).join('.');
}

function cssVars(vars: Record<string, string>): CSSProperties {
  return vars as CSSProperties;
}

// ---------------------------------------------------------------------------
// Option artwork
// ---------------------------------------------------------------------------
function ShapeSvg({ shape }: { shape: ShapeKey }) {
  const paths: Record<ShapeKey, string> = {
    almond: 'M40 6 C55 24 66 52 63 76 C61 94 51 104 40 104 C29 104 19 94 17 76 C14 52 25 24 40 6 Z',
    coffin: 'M26 6 L54 6 C59 34 65 64 62 84 C60 98 52 104 40 104 C28 104 20 98 18 84 C15 64 21 34 26 6 Z',
    square: 'M24 8 L56 8 Q62 8 62 16 C64 44 64 78 60 96 L56 104 L24 104 L20 96 C16 78 16 44 18 16 Q18 8 24 8 Z',
    oval: 'M40 6 C58 6 66 34 66 64 C66 90 56 104 40 104 C24 104 14 90 14 64 C14 34 22 6 40 6 Z',
  };
  return (
    <svg viewBox="0 0 80 112" width="68" height="94" aria-hidden="true">
      <defs>
        <linearGradient id={`shape-${shape}`} x1="0" y1="0" x2="1" y2="1">
          <stop offset="0" stopColor="#fff0f7" />
          <stop offset="0.42" stopColor="#ff9cc7" />
          <stop offset="0.78" stopColor="#b993ff" />
          <stop offset="1" stopColor="#ffe6b8" />
        </linearGradient>
      </defs>
      <path d={paths[shape]} fill={`url(#shape-${shape})`} stroke="rgba(255,255,255,.75)" strokeWidth="2" />
      <path d="M30 30 C26 48 25 68 30 86" fill="none" stroke="rgba(255,255,255,.7)" strokeWidth="5" strokeLinecap="round" />
    </svg>
  );
}

function OptionArt({ step, option }: { step: QuizQuestionKey; option: QuizOption }) {
  const { id } = option;
  if (step === 'type') {
    return (
      <div className={`art-type art-type--${id}`}>
        {id !== 'feet' && (
          <span className="art-hand">
            <i />
            <i />
            <i />
          </span>
        )}
        {id === 'both' && <span className="art-type__plus">+</span>}
        {id !== 'hands' && (
          <span className="art-feet">
            <i />
            <i />
            <i />
            <i />
            <i />
          </span>
        )}
      </div>
    );
  }
  if (step === 'occasion') {
    const Icon = option.icon === 'coffee' ? Coffee : option.icon === 'heart' ? Heart : option.icon === 'crown' ? Crown : Sun;
    return (
      <div className={`art-occasion art-occasion--${id}`}>
        <span className="art-occasion__orb">
          <Icon size={30} strokeWidth={1.5} />
        </span>
      </div>
    );
  }
  if (step === 'length') {
    return (
      <div className="art-length">
        <span className={`art-length__nail art-length__nail--${id}`} />
        <span className="art-length__base" />
      </div>
    );
  }
  if (step === 'shape') {
    return (
      <div className="art-shape">
        <ShapeSvg shape={id as ShapeKey} />
      </div>
    );
  }
  if (step === 'palette') {
    const colors = option.colors ?? [];
    return (
      <div className="art-palette">
        <span className="art-palette__bar">
          {colors.map((color) => (
            <i key={color} style={{ background: color }} />
          ))}
        </span>
        <span className="art-palette__dots">
          {colors.map((color) => (
            <i key={color} style={{ background: color }} />
          ))}
        </span>
      </div>
    );
  }
  if (step === 'finish') {
    return (
      <div className="art-finish">
        <span className={`finish-swatch finish-swatch--${id}`} />
      </div>
    );
  }
  // detail
  const starsByLevel: Record<string, { x: number; y: number; size: number; color: string }[]> = {
    minimal: [{ x: 50, y: 20, size: 15, color: '#ffe08a' }],
    delicate: [
      { x: 28, y: 26, size: 13, color: '#ffe08a' },
      { x: 52, y: 46, size: 15, color: '#ffb0d4' },
      { x: 34, y: 68, size: 12, color: '#b9a2ff' },
    ],
    maximal: [
      { x: 22, y: 18, size: 14, color: '#ffe08a' },
      { x: 64, y: 22, size: 15, color: '#ff8fc4' },
      { x: 46, y: 46, size: 17, color: '#8fe9ff' },
      { x: 24, y: 70, size: 14, color: '#ffb0d4' },
      { x: 62, y: 72, size: 13, color: '#ffe08a' },
    ],
  };
  return (
    <div className="art-detail">
      <span className="art-detail__nail" />
      {starsByLevel[id].map((star, index) => (
        <Sparkles
          key={index}
          className="art-detail__star"
          size={star.size}
          style={{ left: `${star.x}%`, top: `${star.y}%`, color: star.color }}
          aria-hidden="true"
        />
      ))}
    </div>
  );
}

// ---------------------------------------------------------------------------
// Page
// ---------------------------------------------------------------------------
export default function QuizPage() {
  const navigate = useNavigate();
  const location = useLocation();
  const timers = useRef<number[]>([]);

  const [stage, setStage] = useState<'intro' | 'question' | 'analyzing' | 'results'>('intro');
  const [step, setStep] = useState(0);
  const [answers, setAnswers] = useState<Partial<QuizAnswers>>({});
  const [paletteIndex, setPaletteIndex] = useState(0);
  const [pulse, setPulse] = useState<QuizPulse | null>(null);
  const [locked, setLocked] = useState(false);
  const [analysisStep, setAnalysisStep] = useState(0);
  const [result, setResult] = useState<Recommendation[] | null>(null);
  const [copied, setCopied] = useState(false);

  const clearTimers = useCallback(() => {
    timers.current.forEach((id) => window.clearTimeout(id));
    timers.current = [];
  }, []);

  useEffect(() => () => clearTimers(), [clearTimers]);

  // Shared/deep-linked result: /recomendador?a=hands.bride.long.almond.aurora.chrome.maximal
  useEffect(() => {
    const parsed = parseAnswerCode(new URLSearchParams(location.search).get('a'));
    if (parsed) {
      setAnswers(parsed);
      setResult(recommend(parsed));
      setStep(STEPS.length - 1);
      setStage('results');
      setPaletteIndex(4);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // If user re-enters without "a" after a shared state, keep local state; navigation is internal.

  const stepConfig = STEPS[step];
  const completedAnswers = answers as QuizAnswers | null;

  const firePulse = (event: React.MouseEvent<HTMLButtonElement>, color: string) => {
    const rect = event.currentTarget.getBoundingClientRect();
    const hasPointer = event.clientX !== 0 || event.clientY !== 0;
    const x = hasPointer ? event.clientX : rect.left + rect.width / 2;
    const y = hasPointer ? event.clientY : rect.top + rect.height / 2;
    setPulse({ x, y, color, nonce: performance.now() });
  };

  const finishQuiz = (finalAnswers: QuizAnswers) => {
    const recs = recommend(finalAnswers);
    setResult(recs);
    setStage('analyzing');
    setAnalysisStep(0);
    setPaletteIndex(4);
    setLocked(true);
    const code = encodeAnswers(finalAnswers);
    navigate(`/recomendador?a=${encodeURIComponent(code)}`, { replace: true });
    void backend
      .saveQuizSubmission(
        finalAnswers as unknown as Record<string, string>,
        recs.map((r) => r.design.id),
        recs[0].design.id,
        'web',
      )
      .catch(() => {
        /* analytics must never block the result */
      });
    clearTimers();
    timers.current.push(window.setTimeout(() => setAnalysisStep(1), 780));
    timers.current.push(window.setTimeout(() => setAnalysisStep(2), 1580));
    timers.current.push(
      window.setTimeout(() => {
        setStage('results');
        setAnalysisStep(3);
        setLocked(false);
      }, 2450),
    );
  };

  const handleSelect = (option: QuizOption, event: React.MouseEvent<HTMLButtonElement>) => {
    if (locked) return;
    firePulse(event, option.glow);
    setPaletteIndex(option.bgPalette);
    const next = { ...answers, [stepConfig.key]: option.id } as Partial<QuizAnswers>;
    setAnswers(next);

    if (step === STEPS.length - 1) {
      finishQuiz(next as QuizAnswers);
      return;
    }
    setLocked(true);
    const timer = window.setTimeout(() => {
      setStep((s) => Math.min(STEPS.length - 1, s + 1));
      setLocked(false);
    }, 420);
    timers.current.push(timer);
  };

  const handleBack = () => {
    if (locked || stage !== 'question') return;
    if (step === 0) {
      setStage('intro');
    } else {
      setStep(step - 1);
    }
  };

  const restart = () => {
    clearTimers();
    setAnswers({});
    setResult(null);
    setStep(0);
    setStage('intro');
    setLocked(false);
    setAnalysisStep(0);
    setPaletteIndex(0);
    setPulse(null);
    setCopied(false);
    navigate('/recomendador', { replace: true });
  };

  const shareResult = async () => {
    if (!result || !completedAnswers) return;
    const top = result[0];
    const url = `${window.location.origin}/recomendador?a=${encodeURIComponent(encodeAnswers(completedAnswers))}`;
    const text = `✨ Mi look ideal en Lady's Spa es ${top.design.name} (${top.score}% de match). Descubre el tuyo: ${url}`;
    try {
      if (navigator.share) {
        await navigator.share({ title: "Mi look ideal en Lady's Spa", text: `Mi look ideal es ${top.design.name}`, url });
        return;
      }
      await navigator.clipboard.writeText(text);
      setCopied(true);
      window.setTimeout(() => setCopied(false), 2400);
    } catch {
      try {
        await navigator.clipboard.writeText(text);
        setCopied(true);
        window.setTimeout(() => setCopied(false), 2400);
      } catch {
        window.prompt('Copia tu resultado:', text);
      }
    }
  };

  const topBarLabel =
    stage === 'question'
      ? `Pregunta ${step + 1} de ${STEPS.length}`
      : stage === 'analyzing'
        ? 'Analizando tu estilo'
        : stage === 'results'
          ? 'Resultado listo'
          : 'Style Finder';

  return (
    <div className={`quiz quiz--${stage}`}>
      <QuizBackground paletteIndex={paletteIndex} pulse={pulse} />
      <div className="quiz__vignette" aria-hidden="true" />

      <header className="quiz__top">
        <Logo variant="dark" compact />
        <span className="quiz__top-label">
          {stage === 'question' && (
            <span className="quiz__top-dots" aria-hidden="true">
              {STEPS.map((_, i) => (
                <i key={i} className={i <= step ? 'is-on' : ''} />
              ))}
            </span>
          )}
          {topBarLabel}
        </span>
        <Link to="/" className="quiz__exit">
          <X size={15} />
          Salir
        </Link>
      </header>

      {stage === 'intro' && (
        <main className="quiz__main quiz__main--intro">
          <div className="quiz__intro-grid">
            <div className="quiz__intro-copy">
              <span className="quiz__badge">
                <Sparkles size={14} />
                Style Finder · 7 preguntas
              </span>
              <h1>
                Encuentra el diseño que <em>ya es tuyo</em>.
              </h1>
              <p>
                Un cuestionario visual que se ilumina con cada respuesta. Cuéntanos tu ocasión, tu paleta y tu forma
                favorita; nuestro sistema cruza tus gustos con 12 looks curados y te revela tus tres matches perfectos.
              </p>
              <div className="quiz__intro-actions">
                <button type="button" className="btn btn--neon btn--lg" onClick={() => setStage('question')}>
                  <Sparkles size={18} />
                  Comenzar el test
                  <ArrowRight size={17} className="icon-arrow" />
                </button>
                <span className="quiz__intro-meta">1 minuto · Sin registro · Resultado inmediato</span>
              </div>
            </div>

            <div className="quiz__intro-visual" aria-hidden="true">
              <span className="quiz__intro-ring" />
              <div className="quiz__intro-card quiz__intro-card--a">
                <img src="/images/designs/aurora-bloom.webp" alt="" />
              </div>
              <div className="quiz__intro-card quiz__intro-card--b">
                <img src="/images/designs/berry-chrome.webp" alt="" />
              </div>
              <div className="quiz__intro-card quiz__intro-card--c">
                <img src="/images/designs/glazed-muse.webp" alt="" />
              </div>
              <div className="quiz__intro-bubble quiz__intro-bubble--top">
                <Sparkles size={13} /> 12 looks curados
              </div>
              <div className="quiz__intro-bubble quiz__intro-bubble--bottom">
                <i className="quiz__intro-dot" /> Tu match en segundos
              </div>
            </div>
          </div>
        </main>
      )}

      {stage === 'question' && (
        <main className={`quiz__main quiz__main--question quiz__main--step-${stepConfig.key}`}>
          <div className="quiz__question-head" key={stepConfig.key}>
            <span className="quiz__kicker">
              <i />
              {stepConfig.kicker}
            </span>
            <h2>{stepConfig.title}</h2>
            <p>{stepConfig.subtitle}</p>
          </div>

          <div
            className={`quiz__options quiz__options--cols-${stepConfig.columns} quiz__options--${stepConfig.key}`}
            role="group"
            aria-label={stepConfig.kicker}
          >
            {stepConfig.options.map((option, index) => {
              const selected = answers[stepConfig.key] === option.id;
              return (
                <button
                  key={option.id}
                  type="button"
                  className={`q-option ${selected ? 'is-selected' : ''}`}
                  style={cssVars({ '--glow': option.glow, '--i': String(index) })}
                  aria-pressed={selected}
                  disabled={locked}
                  onClick={(event) => handleSelect(option, event)}
                >
                  <span className="q-option__art">
                    <OptionArt step={stepConfig.key} option={option} />
                  </span>
                  <span className="q-option__copy">
                    <strong>{option.label}</strong>
                    <small>{option.hint}</small>
                  </span>
                  <span className="q-option__check" aria-hidden="true">
                    <Check size={14} strokeWidth={3} />
                  </span>
                </button>
              );
            })}
          </div>

          <div className="quiz__nav">
            <button type="button" className="quiz__back" onClick={handleBack} disabled={locked}>
              <ArrowLeft size={16} />
              {step === 0 ? 'Volver al inicio' : 'Pregunta anterior'}
            </button>
            <span className="quiz__hint">Toca una opción para continuar · tu elección ilumina el fondo</span>
          </div>
        </main>
      )}

      {stage === 'analyzing' && (
        <main className="quiz__main quiz__main--analyzing">
          <div className="analyzing">
            <div className="analyzing__orb" aria-hidden="true">
              <span className="analyzing__ring analyzing__ring--one" />
              <span className="analyzing__ring analyzing__ring--two" />
              <span className="analyzing__ring analyzing__ring--three" />
              <span className="analyzing__core">
                <Sparkles size={34} strokeWidth={1.3} />
              </span>
            </div>
            <h2>
              Creando tu <em>moodboard</em>…
            </h2>
            <p className="analyzing__status" key={analysisStep}>
              {ANALYSIS_MESSAGES[Math.min(analysisStep, 2)]}
            </p>
            <div className="analyzing__bar" aria-hidden="true">
              <span style={{ width: `${[26, 58, 86, 100][Math.min(analysisStep, 3)]}%` }} />
            </div>
            <div className="analyzing__chips">
              <span>7 respuestas</span>
              <span>12 looks</span>
              <span>1 match perfecto</span>
            </div>
          </div>
        </main>
      )}

      {stage === 'results' && result && completedAnswers && (
        <main className="quiz__main quiz__main--results">
          <div className="results">
            <div className="results__head">
              <span className="quiz__badge">
                <Sparkles size={14} />
                Tu estilo descifrado
              </span>
              <h1>
                Tu look es <em>{result[0].design.name}</em>.
              </h1>
              <p>
                {matchLabel(result[0].score)}: analizamos tus 7 respuestas entre 12 diseños y estos son los tres que
                más se parecen a ti.
              </p>
            </div>

            <article className="result-hero">
              <div className="result-hero__image">
                <span className="result-hero__glow" aria-hidden="true" />
                <img src={result[0].design.image} alt={`Diseño ${result[0].design.name}: ${result[0].design.subtitle}`} />
                <span className="result-hero__tag">
                  <Sparkles size={13} />
                  Look #1 · {result[0].design.type === 'hands' ? 'Manos' : 'Pies'}
                </span>
              </div>
              <div className="result-hero__body">
                <div className="result-hero__top">
                  <div className="score-ring" aria-label={`${result[0].score} por ciento de coincidencia`}>
                    <svg viewBox="0 0 46 46" aria-hidden="true">
                      <defs>
                        <linearGradient id="scoreGradient" x1="0" y1="0" x2="1" y2="1">
                          <stop offset="0" stopColor="#ff3ea5" />
                          <stop offset="0.55" stopColor="#9a6bff" />
                          <stop offset="1" stopColor="#3fe0ff" />
                        </linearGradient>
                      </defs>
                      <circle cx="23" cy="23" r="19.5" fill="none" stroke="rgba(255,255,255,.14)" strokeWidth="3" />
                      <circle
                        cx="23"
                        cy="23"
                        r="19.5"
                        fill="none"
                        stroke="url(#scoreGradient)"
                        strokeWidth="3.2"
                        strokeLinecap="round"
                        pathLength={100}
                        strokeDasharray={`${result[0].score} 100`}
                        transform="rotate(-90 23 23)"
                      />
                    </svg>
                    <span>
                      <strong>{result[0].score}%</strong>
                      <small>match</small>
                    </span>
                  </div>
                  <div>
                    <span className="result-hero__eyebrow">{result[0].design.tag}</span>
                    <h2>{result[0].design.name}</h2>
                    <p className="result-hero__sub">{result[0].design.subtitle}</p>
                  </div>
                </div>

                <p className="result-hero__desc">{result[0].design.description}</p>

                <div className="result-hero__palette">
                  <small>Tu paleta en este look</small>
                  <div>
                    {result[0].design.colors.map((color) => (
                      <span key={color} style={{ background: color }} />
                    ))}
                    <em>{PALETTE_META[completedAnswers.palette].name}</em>
                  </div>
                </div>

                <div className="result-reasons">
                  <h3>¿Por qué es tuyo?</h3>
                  <ul>
                    {result[0].reasons.map((reason) => (
                      <li key={reason}>
                        <CheckCircle2 size={17} />
                        {reason}
                      </li>
                    ))}
                  </ul>
                </div>

                <div className="result-hero__actions">
                  <Link
                    to={`/agenda?look=${result[0].design.id}&service=${suggestedServiceFor(completedAnswers, result[0].design)}`}
                    className="btn btn--neon btn--lg"
                  >
                    <Calendar size={18} />
                    Agendar este look
                    <ArrowRight size={17} className="icon-arrow" />
                  </Link>
                  <button type="button" className="btn btn--ghost-light btn--lg" onClick={shareResult}>
                    <Share2 size={17} />
                    {copied ? '¡Enlace copiado!' : 'Compartir resultado'}
                  </button>
                </div>
              </div>
            </article>

            <div className="result-alt-grid">
              {result.slice(1).map((rec, index) => (
                <article className="result-alt" key={rec.design.id}>
                  <div className="result-alt__image">
                    <img src={rec.design.image} alt={`Diseño ${rec.design.name}: ${rec.design.subtitle}`} loading="lazy" />
                    <span className="result-alt__score">{rec.score}% match</span>
                  </div>
                  <div className="result-alt__body">
                    <span className="result-alt__kicker">Alternativa #{index + 2} · {rec.design.tag}</span>
                    <h3>{rec.design.name}</h3>
                    <p className="result-alt__sub">{rec.design.subtitle}</p>
                    <p className="result-alt__desc">{rec.design.description}</p>
                    <div className="result-alt__colors" aria-hidden="true">
                      {rec.design.colors.map((color) => (
                        <span key={color} style={{ background: color }} />
                      ))}
                    </div>
                    <Link
                      to={`/agenda?look=${rec.design.id}&service=${suggestedServiceFor(completedAnswers, rec.design)}`}
                      className="btn btn--ghost-light btn--sm result-alt__cta"
                    >
                      Elegir este look
                      <ArrowRight size={15} />
                    </Link>
                  </div>
                </article>
              ))}
            </div>

            <div className="results__footer">
              <button type="button" className="quiz__back" onClick={restart}>
                <RotateCcw size={16} />
                Volver a hacer el test
              </button>
              <Link to="/agenda" className="quiz__footer-link">
                Prefiero elegir otro servicio
                <ArrowRight size={15} />
              </Link>
            </div>
          </div>
        </main>
      )}

      <footer className="quiz__foot">
        <span>Lady&apos;s Spa · Style Finder</span>
        <span className="quiz__foot-mid">Hecho para enamorarte de tus manos</span>
        <span>12 looks · 7 preguntas</span>
      </footer>
    </div>
  );
}
