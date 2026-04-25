import { forEachTrailingCommentRange } from "typescript";

export function numberToColor(num: number) {


 //Si el numero es > 2048, lo bajo 10 potencias de 2 
    while (logOfTwo(num) > 11) {
        for (let i = 0; i < 11; i++) {
                num = num /= 2;
        }
    }
//Asigno un color a cada potencia de 2 en forma ciclica
    switch (num) {  
        case 2: return "lightgreen";
        case 4: return "green";
        case 8: return "yellow";
        case 16: return "orange";
        case 32: return "red";
        case 64: return "purple";
        case 128: return "pink"; 
        case 256: return "brown";
        case 512: return "cyan";
        case 1024: return "magenta";
        case 2048: return "gold";
        default: return "black";    
    }
}
//Funcion que retorna el logaritmo en base 2 de un numero
export function logOfTwo(num: number): number {
    let power = 0;
    while (num > 1) {
        num /= 2;
        power++;
    }
    return power;
}

export function delay(milliseconds: number) {
    return new Promise(resolve => setTimeout(resolve, milliseconds));
}