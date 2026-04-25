import { useEffect, useState, useRef } from 'react';
import PengineClient, { PrologTerm } from './PengineClient';
import Board from './Board';
import Block from './Block';
import { delay } from './util';
import { playSound } from './soundPlayer';

export type Grid = (number | "-")[];
interface EffectTerm extends PrologTerm {
  functor: "effect";
  args: [Grid, EffectInfoTerm[]];
}

type EffectInfoTerm = NewBlockTerm | RemovedMinimumTerm | NewMaximumTerm | PrologTerm;

interface NewBlockTerm extends PrologTerm {
  functor: "newBlock";
  args: [number, number, number]; // [value, position, comboLevel]
}

interface RemovedMinimumTerm extends PrologTerm {
  functor: "removedMinimum";
  args: [number, number[]];
}

interface NewMaximumTerm extends PrologTerm {
  functor: "newMaximum";
  args: [number, number];
}

interface Notification {
  id: number;
  type: 'newMaximum' | 'removedMinimum' | 'newRangeBlock';
  message: string;
  visible: boolean;
}

interface ComboDisplay {
  id: number;
  position: number;
  comboLevel: number;
  visible: boolean;
}

interface ColumnHint {
  column: number;
  hints: string[];
  hasSpace: boolean;
}

function Game() {
  // State
  const [pengine, setPengine] = useState<any>(null);
  const [grid, setGrid] = useState<Grid | null>(null);
  const [numOfColumns, setNumOfColumns] = useState<number | null>(null);
  const [score, setScore] = useState<number>(0);
  const [shootBlock, setShootBlock] = useState<number | null>(null);
  const [nextBlock, setNextBlock] = useState<number | null>(null);
  const [waiting, setWaiting] = useState<boolean>(false);
  const [notifications, setNotifications] = useState<Notification[]>([]);

  const [comboDisplays, setComboDisplays] = useState<ComboDisplay[]>([]);

  const [nextBlockVisible, setNextBlockVisible] = useState<boolean>(false);
  const [trueNextBlock, setTrueNextBlock] = useState<number | null>(null);
  const [powerUpTimer, setPowerUpTimer] = useState<NodeJS.Timeout | null>(null);
  const [remainingTime, setRemainingTime] = useState<number>(0);
  const [countdownTimer, setCountdownTimer] = useState<NodeJS.Timeout | null>(null);

  // Estados para el booster Hint
  const [showHints, setShowHints] = useState<boolean>(false);
  const [columnHints, setColumnHints] = useState<ColumnHint[]>([]);

  // Estado para tracking del rango de bloques - usando useRef para evitar re-renders innecesarios
  const previousRangeRef = useRef<number[]>([2, 4]); // Rango inicial

  useEffect(() => {
    // This is executed just once, after the first render.
    connectToPenginesServer();
  }, []);

  useEffect(() => {
    if (pengine) {
      // This is executed after pengine was set.
      initGame();
    }
  }, [pengine]);

  useEffect(() => {
    return () => {
      if (powerUpTimer) clearTimeout(powerUpTimer);
      if (countdownTimer) clearInterval(countdownTimer);
    };
  }, [powerUpTimer, countdownTimer]);

  // Efecto para verificar nuevos bloques en el rango cuando cambia la grilla
  useEffect(() => {
    if (grid && pengine && !waiting) {
      checkForNewRangeBlocks(grid);
    }
  }, [grid, pengine]); // Solo se ejecuta cuando cambia la grilla

  async function connectToPenginesServer() {
    setPengine(await PengineClient.create()); // Await until the server is initialized
  }

  async function initGame() {
    const queryS = 'init(Grid, NumOfColumns), randomBlock(Grid, Block), randomBlock(Grid, NextBlock)';
    const response = await pengine!.query(queryS);
    setGrid(response['Grid']);
    setShootBlock(response['Block']);
    setNextBlock(response['NextBlock']);
    setTrueNextBlock(response['NextBlock']);
    setNumOfColumns(response['NumOfColumns']);
    
    // Inicializar el rango inicial
    await initializeInitialRange(response['Grid']);
  }

  async function initializeInitialRange(initialGrid: Grid) {
    if (!pengine) return;
    
    try {
      const gridS = JSON.stringify(initialGrid).replace(/"/g, '');
      const rangeQuery = `maxInGrid(${gridS}, Max), rangeList(Max, Range)`;
      const response = await pengine.query(rangeQuery);
      
      if (response && response['Range']) {
        previousRangeRef.current = response['Range'];
      }
    } catch (error) {
      console.error('Error al inicializar el rango:', error);
    }
  }

  async function checkForNewRangeBlocks(currentGrid: Grid) {
    if (!pengine || waiting) return;
    
    try {
      const gridS = JSON.stringify(currentGrid).replace(/"/g, '');
      const rangeQuery = `maxInGrid(${gridS}, Max), rangeList(Max, Range)`;
      const response = await pengine.query(rangeQuery);
      
      if (response && response['Range']) {
        const currentRange = response['Range'];
        const previousRange = previousRangeRef.current;
        
        // Encontrar bloques que están en el rango actual pero no en el anterior
        const newBlocks = currentRange.filter((block: number) => !previousRange.includes(block));
        
        // Solo mostrar notificaciones si hay nuevos bloques
        if (newBlocks.length > 0) {
          newBlocks.forEach((block: number) => {
            showNotification('newRangeBlock', `¡Bloque ${block} agregado al rango de Disparo!`);
          });
        }
        
        // Actualizar el rango anterior solo si cambió
        if (JSON.stringify(currentRange) !== JSON.stringify(previousRange)) {
          previousRangeRef.current = currentRange;
        }
      }
    } catch (error) {
      console.error('Error al verificar nuevos bloques en el rango:', error);
    }
  }

  function showNotification(type: 'newMaximum' | 'removedMinimum' | 'newRangeBlock', message: string) {
    const id = Date.now() + Math.random(); // Evitar IDs duplicados
    const notification: Notification = {
      id,
      type,
      message,
      visible: true
    };

    setNotifications(prev => [...prev, notification]);

    // Ocultar después de 3 segundos
    setTimeout(() => {
      setNotifications(prev => 
        prev.map(n => n.id === id ? { ...n, visible: false } : n)
      );
      
      // Remover completamente después de la animación
      setTimeout(() => {
        setNotifications(prev => prev.filter(n => n.id !== id));
      }, 300);
    }, 3000);
  }

  function activatePowerUp() {
    if (nextBlockVisible) return; // Ya está activo
    
    setNextBlockVisible(true);
    setRemainingTime(60); // 60 segundos
    
    // Timer para ocultar el power-up después de 1 minuto
    const timer = setTimeout(() => {
      setNextBlockVisible(false);
      setRemainingTime(0);
      if (countdownTimer) {
        clearInterval(countdownTimer);
        setCountdownTimer(null);
      }
    }, 60000);
    
    setPowerUpTimer(timer);
    
    // Countdown timer para mostrar tiempo restante
    const countdown = setInterval(() => {
      setRemainingTime(prev => {
        if (prev <= 1) {
          clearInterval(countdown);
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    
    setCountdownTimer(countdown);
  }

  async function activateHintBooster() {
    if (waiting || shootBlock === null || numOfColumns === null || grid === null) return;

    const hints: ColumnHint[] = [];
    
    for (let column = 1; column <= numOfColumns; column++) {
      try {
        // Verificar si la columna tiene espacio
        const gridS = JSON.stringify(grid).replace(/"/g, '');
        const spaceQuery = `column_has_space(${gridS}, ${column}, ${numOfColumns})`;
        const hasSpaceResponse = await pengine.query(spaceQuery);
        
        if (!hasSpaceResponse) {
          // No hay espacio en esta columna
          hints.push({
            column,
            hints: ['Sin espacio'],
            hasSpace: false
          });
          continue;
        }

        // Simular el disparo para obtener los efectos
        const queryS = `shoot(${shootBlock}, ${column}, ${gridS}, ${numOfColumns}, Effects)`;
        const response = await pengine.query(queryS);
        
        if (response && response['Effects']) {
          const effects = response['Effects'];
          const columnHints = analyzeEffects(effects);
          hints.push({
            column,
            hints: columnHints.length > 0 ? columnHints : ['Sin cambios'],
            hasSpace: true
          });
        } else {
          hints.push({
            column,
            hints: ['Sin cambios'],
            hasSpace: true
          });
        }
      } catch (error) {
        hints.push({
          column,
          hints: ['Error'],
          hasSpace: false
        });
      }
    }

    setColumnHints(hints);
    setShowHints(true);
  }

  function analyzeEffects(effects: EffectTerm[]): string[] {
    const hints: string[] = [];
    let totalScore = 0;
    let maxCombo = 0;
    const newBlocks: number[] = [];
    let hasNewMaximum = false;
    let hasRemovedMinimum = false;

    effects.forEach(effect => {
      const [, effectInfo] = effect.args;
      
      effectInfo.forEach(info => {
        switch (info.functor) {
          case 'newBlock':
            const [blockValue, , comboLevel] = info.args;
            newBlocks.push(blockValue);
            totalScore += blockValue;
            maxCombo = Math.max(maxCombo, comboLevel);
            break;
          case 'newMaximum':
            const newMaxValue = info.args[0];
            if(newMaxValue >= 512)
              hasNewMaximum = true;
            break;
          case 'removedMinimum':
            hasRemovedMinimum = true;
            break;
        }
      });
    });

    // Crear hints basados en el análisis
    if (newBlocks.length > 0) {
      const maxBlock = Math.max(...newBlocks);
      hints.push(`Bloque ${maxBlock}`);
    }

    if (maxCombo > 1) {
      hints.push(`Combo x${maxCombo}`);
    }

    if (totalScore > 0) {
      hints.push(`+${totalScore} pts`);
    }

    if (hasNewMaximum) {
      hints.push('¡Nuevo máximo!');
    }

    if (hasRemovedMinimum) {
      hints.push('¡Elimina mínimos!');
    }

    return hints;
  }

  function hideHints() {
    setShowHints(false);
    setColumnHints([]);
  }

  function showComboDisplay(position: number, comboLevel: number) {
    // Solo mostrar combo si es nivel 2 o superior
    if (comboLevel < 2) return;

    const id = Date.now() + Math.random();
    const comboDisplay: ComboDisplay = {
      id,
      position,
      comboLevel,
      visible: true
    };

    setComboDisplays(prev => [...prev, comboDisplay]);

    // Ocultar después de 2 segundos
    setTimeout(() => {
      setComboDisplays(prev => 
        prev.map(c => c.id === id ? { ...c, visible: false } : c)
      );
      
      // Remover completamente después de la animación
      setTimeout(() => {
        setComboDisplays(prev => prev.filter(c => c.id !== id));
      }, 300);
    }, 2000);
  }

  function getPositionStyle(position: number): React.CSSProperties {
    if (!numOfColumns) return {};
    
    const row = Math.floor(position / numOfColumns);
    const col = position % numOfColumns;
    
    return {
      position: 'absolute',
      left: `${col * 60 + 30}px`, // Asumiendo que cada celda tiene 60px de ancho
      top: `${row * 60 + 10}px`,  // Asumiendo que cada celda tiene 60px de alto
      transform: 'translateX(-50%)',
      zIndex: 1000,
    };
  }

  /**
   * Called when the player clicks on a lane.
   */
  async function handleLaneClick(lane: number) {
    if (waiting || shootBlock === null || numOfColumns === null) return;

    // Ocultar hints al hacer una jugada
    hideHints();

    const gridS = JSON.stringify(grid).replace(/"/g, '');
    const queryS = `shoot(${shootBlock}, ${lane}, ${gridS}, ${numOfColumns}, Effects), last(Effects, effect(RGrid,_)), randomBlock(RGrid, NewNextBlock)`;

    setWaiting(true);
    const response = await pengine.query(queryS);
    if (response) {
      animateEffect(response['Effects']);
      playSound('/sounds/new_block.mp3');
      const newNext = response['NewNextBlock'];

      // El que se va a lanzar ahora es el actual "nextBlock"
      
  const currentGrid = response['Effects'][response['Effects'].length - 1].args[0]; // RGrid final
  const gridS = JSON.stringify(currentGrid).replace(/"/g, '');
  const rangeResp = await pengine.query(`maxInGrid(${gridS}, Max), rangeList(Max, Range)`);
  const validRange: number[] = rangeResp?.Range || [];

  if (validRange.includes(trueNextBlock!)) {
    setShootBlock(trueNextBlock);
  } else {
    // No es válido: reemplazarlo por uno nuevo válido
    const regen = await pengine.query(`randomBlock(${gridS}, ValidNext)`);
    const validNext = regen?.ValidNext;
    setShootBlock(validNext);
  }

  setTrueNextBlock(newNext);

    } else {
      setWaiting(false);
    }
  }

  /**
   * Displays each grid of the sequence as the current grid in 1sec intervals, and considers the other effect information.
   * @param effects The list of effects to be animated.
   */
  async function animateEffect(effects: EffectTerm[]) {
    const effect = effects[0];    
    const [effectGrid, effectInfo] = effect.args;
    setGrid(effectGrid);
    
    effectInfo.forEach((effectInfoItem) => {
      const { functor, args } = effectInfoItem;
      switch (functor) {
        case 'newBlock':
          const [blockValue, blockPosition, comboLevel] = args;
          playSound('/sounds/combo.mp3');
          setScore(score => score + blockValue);
          showComboDisplay(blockPosition, comboLevel);
          break;
        case 'newMaximum':
          playSound('/sounds/new_maximum.mp3');
          const newMaxValue = args[0];
          if(newMaxValue >= 512)
            showNotification('newMaximum', `¡Nuevo máximo desbloqueado: ${newMaxValue}!`);

          break;
        case 'removedMinimum':
          const removedValue = args[0];
          //const valueAddRange = args[2].last;
          playSound('/sounds/removed_minimum.mp3');
          showNotification('removedMinimum', `¡Bloque ${removedValue} eliminado!`);
          if(removedValue >= 1024)
            showNotification('removedMinimum', `¡Eliminado bloque grande: ${removedValue}!`);
          break;
        default:
          break;
      }
    });
    
    const restRGrids = effects.slice(1);
    if (restRGrids.length === 0) {
      setWaiting(false);
      return;
    }
    await delay(50);  
    animateEffect(restRGrids);
  }

  if (grid === null) {
    return null;
  }
  
  return (
    <div className="game">
      <div className="header">
        <div className="score">{score}</div>
      </div>
      
      {/* Contenedor de notificaciones */}
      <div className="notifications-container">
        {notifications.map(notification => (
          <div
            key={notification.id}
            className={`notification ${notification.type} ${notification.visible ? 'visible' : 'hidden'}`}
          >
            {notification.message}
          </div>
        ))}
      </div>

      {/* Contenedor de hints */}
     <div className="board-container" style={{ position: 'relative' }}>
  {/* Hints arriba de las columnas */}
  {showHints && (
    <div className="hints-container">
      {columnHints.map(hint => (
        <div
          key={hint.column}
          className={`column-hint ${!hint.hasSpace ? 'no-space' : ''}`}
          style={{ left: `${(hint.column - 1) * 76 + 36}px`, top: '-20px' }}

        >
          {hint.hints.map((hintText, index) => (
            <div key={index} className="hint-text">{hintText}</div>
          ))}
        </div>
      ))}
    </div>
  )}

  {/* Tablero principal */}
  <Board
    grid={grid}
    numOfColumns={numOfColumns!}
    onLaneClick={handleLaneClick}
  />

  {/* Efecto de combos animados */}
  {comboDisplays.map(combo => (
    <div
      key={combo.id}
      className={`combo-display ${combo.visible ? 'visible' : 'hidden'}`}
      style={getPositionStyle(combo.position)}
    >
      COMBO x{combo.comboLevel}
    </div>
  ))}
</div>

      
      <div className='footer'>
        {/* Booster Hint a la izquierda */}
        <div className='hint-booster-section'>
          <button 
            className={`hint-booster-btn ${showHints ? 'active' : ''}`}
            onClick={showHints ? hideHints : activateHintBooster}
            disabled={waiting}
            title={showHints ? "Ocultar pistas" : "Mostrar pistas de jugada"}
          >
            {showHints ? '❌' : '💡'}
          </button>
        </div>

        <div className='blockShoot'>
          <Block value={shootBlock!} position={[0, 0]} />
        </div>
        
        {/* Power-up section */}
        <div className='powerup-section'>
          {!nextBlockVisible ? (
            <button 
              className={`powerup-btn`}
              onClick={activatePowerUp}
              disabled={waiting}
              title="Ver siguiente bloque por 1 minuto"
            >
              👁️
            </button>
          ) : (
            <div className="powerup-btn active transformed-preview">
              <span className="next-label">SIGUIENTE:</span>
              <Block value={trueNextBlock!} position={[0, 0]} />
              <span className="timer">{remainingTime}s</span>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}

export default Game;