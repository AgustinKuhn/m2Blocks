import { numberToColor } from './util';

export type Position = [number, number];
interface BlockProps {
    value: number;
    position: Position;
}

// Función para formatear números grandes (potencias de 2)
function formatNumber(num: number): string {
    if (num === 0) return "";
    
    if (num >= 1048576) { // 2^20 = 1,048,576 ≈ 1M
        return Math.floor(num / 1000000) + 'M';
    }
    if (num >= 16384) { // 2^14 = 16,384 ≈ 16K
        return Math.floor(num / 1000) + 'K';
    }
    
    return num.toString();
}

function Block({ value, position }: BlockProps) {
    const [row, column] = position;

    return (
        <div
            className="block"
            style={{
                backgroundColor: numberToColor(value),
                color: "black", 
                gridRow: row + 1,
                gridColumn: column + 1
            }}
        >
            {formatNumber(value)}
        </div>
    );
}

export default Block;