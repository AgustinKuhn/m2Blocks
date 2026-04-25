import Block, { Position } from './Block';
import { Grid } from './Game';

interface BoardProps {
    grid: Grid;
    numOfColumns: number;
    onLaneClick: (lane: number) => void;
}

function Board({ grid, numOfColumns, onLaneClick }: BoardProps) {
    const numOfRows = grid.length / numOfColumns;

    return (
        <section className="board">
            <div
                className="blocks"
                style={{
                    display: 'grid',
                    gridTemplateColumns: `repeat(${numOfColumns}, 70px)`,
                    gridTemplateRows: `repeat(${numOfRows}, 70px)`,
                }}
            >
                {Array.from({ length: numOfColumns }).map((_, colIdx) => (
                    <button
                        type="button"
                        className="lane"
                        style={{
                            gridColumn: colIdx + 1,
                            gridRow: `1 / span ${numOfRows}`,
                        }}
                        onClick={() => onLaneClick(colIdx + 1)}
                        key={colIdx}
                        aria-label={`Lane ${colIdx + 1}`}
                        tabIndex={0}
                    />
                ))}
                {grid.map((cell, idx) => {
                    if (cell === "-") return null;
                    const pos: Position = [
                        Math.floor(idx / numOfColumns),
                        idx % numOfColumns,
                    ];
                    return (
                        <Block
                            value={cell}
                            position={pos}
                            key={idx}
                        />
                    );
                })}
            </div>
        </section>
    );
}

export default Board;