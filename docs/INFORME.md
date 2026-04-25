# Informe de la Resolución del Proyecto

_M2 Blocks - Lógica para Cs. de la Computación - 2025_

**Comisión `[45]`**:

- `[Kuhn Agustin]`
- `[Mendez Dominguez Luis Enrique]`
- `[German Stoessel]`

---

## Resumen Ejecutivo

Este informe presenta la implementación completa del juego M2 Blocks, un puzzle inspirado en 2048 con mecánicas de disparo y fusión de bloques. La solución combina una lógica robusta en Prolog para el manejo del estado del juego con una interfaz interactiva en React, incluyendo funcionalidades extra como boosters y efectos visuales avanzados.

## Implementación en Prolog

### Estrategia General

La implementación en Prolog se estructuró en torno a tres pilares fundamentales:

1. **Generación dinámica de bloques** con escalado progresivo.
2. **Sistema de fusiones simultáneas** con detección de combos.
3. **Manejo de efectos en cascada** con eliminación automática de bloques mínimos.

### Generación de Bloques Aleatorios

#### Problema Principal

El desafío central fue crear un sistema que mantenga el equilibrio del juego, evitando que bloques muy pequeños saturen la grilla en etapas avanzadas.

#### Solución Implementada

```prolog
rangeList(Max, List) :-
    range_list_by_table(Max, List0),
    get_minimum_to_remove(Max, Minimos),
    (Minimos == none ->
        List = List0
    ;
        exclude({Minimos}/[X]>>member(X, Minimos), List0, List)
    ).
```

**Estrategia de escalado:**

- **Hasta 16384**: Tabla fija predefinida que controla precisamente la progresión.
- **Desde 16385**: Generación automática usando la fórmula `2^(n-9)` hasta `2^(n-4)` donde n es el exponente del máximo.
- **Filtrado dinámico**: Eliminación de valores mínimos según la fórmula `Min = 2^(log2(Max) - 10)`.

Esta aproximación garantiza que el juego mantenga su dificultad progresiva sin volverse imposible por saturación de bloques pequeños.

### Sistema de Fusiones Simultáneas

#### Desafío Técnico

Implementar fusiones que ocurran simultáneamente sobre el estado original de la grilla, evitando interferencias entre grupos de fusión adyacentes.

#### Algoritmo de Flood Fill

```prolog
find_merge_group(Grid, NumOfColumns, Index, Value, Visited, MergeGroup) :-
    \+ member(Index, Visited),
    position(Grid, Index, CellValue),
    (CellValue == Value ->
        NewVisited = [Index | Visited],
        findall(AdjIndex, adjacent_index(Grid, Index, NumOfColumns, AdjIndex), Adjacent),
        find_merge_group_list(Grid, NumOfColumns, Adjacent, Value, NewVisited, RestGroups),
        append([Index], RestGroups, MergeGroup)
    ;
        MergeGroup = []
    ).
```

**Características clave:**

- Detección de grupos conexos usando flood fill.
- Procesamiento simultáneo de todas las fusiones.
- Preservación del estado original para cálculos consistentes.
- Sistema de combos con niveles incrementales.

### Manejo de Efectos en Cascada

#### Arquitectura de Efectos

El sistema procesa efectos en el siguiente orden:

1. **Inserción** del bloque disparado.
2. **Fusiones iniciales** con detección de combos.
3. **Aplicación de gravedad**
4. **Verificación de nuevos máximos** y eliminación de mínimos.
5. **Fusiones adicionales** post-eliminación.

## Casos de Test Significativos

### Test 1: Fusión Básica

**Escenario**: Disparo de bloque 4 en columna con otro bloque 4 adyacente.
**Resultado Esperado**: Fusión en bloque 8.
**Resultado Obtenido**: ✅ Correcto

| ![](/docs/images/caso1-1.png) | ![](/docs/images/caso1-2.png) | ![](/docs/images/caso1-3.png) |
| :---------------------------: | :---------------------------: | :---------------------------: |
|           Imagen 1            |           Imagen 2            |           Imagen 3            |

### Test 2: Fusiones Simultáneas

**Escenario**: Disparo que genera múltiples grupos de fusión al mismo tiempo.
**Resultado Esperado**: Todos los grupos se fusionan simultáneamente sin interferencias.
**Resultado Obtenido**: ✅ Correcto

| ![](/docs/images/caso2-1.png) | ![](/docs/images/caso2-2.png) | ![](/docs/images/caso2-3.png) | ![](/docs/images/caso2-4.png) |
| :---------------------------: | :---------------------------: | :---------------------------: | :---------------------------: |
|           Imagen 1            |           Imagen 2            |           Imagen 3            |           Imagen 4            |

### Test 3: Eliminación de Bloques Mínimos

**Escenario**: Alcanzar valor 1024 debería eliminar todos los bloques 2.
**Resultado Esperado**: Eliminación automática con notificación.
**Resultado Obtenido**: ✅ Correcto

| ![](/docs/images/caso3-1.png) | ![](/docs/images/caso3-2.png) |
| :---------------------------: | :---------------------------: |
|           Imagen 1            |           Imagen 2            |

### Test 4: Booster de Hints

**Escenario**: Activación del booster con análisis de todas las columnas.
**Resultado Esperado**: Hints precisos para cada columna disponible.
**Resultado Obtenido**: ✅ Correcto

| ![](/docs/images/caso4-1.png) | ![](/docs/images/caso4-2.png) | ![](/docs/images/caso4-3.png) |
| :---------------------------: | :---------------------------: | :---------------------------: |
|           Imagen 1            |           Imagen 2            |           Imagen 3            |

## Aspectos Positivos de la Resolución

### 1. Robustez del Sistema de Fusiones

- Manejo correcto de casos edge como fusiones adyacentes.
- Preservación de consistencia en el estado de la grilla.
- Procesamiento eficiente de múltiples fusiones simultáneas.

### 2. Escalabilidad del Algoritmo

- Generación automática para valores > 16384.
- Fórmulas matemáticas que mantienen balance del juego.
- Adaptación dinámica del rango de bloques.

### 3. Experiencia de Usuario Mejorada

- Boosters funcionales que agregan estrategia.
- Feedback visual y auditivo comprensivo.
- Animaciones fluidas y responsivas.

### 4. Separación de Responsabilidades

- Lógica de juego completamente en Prolog.
- UI y experiencia de usuario en React.
- Comunicación clara entre capas.

## Desafíos Encontrados y Soluciones

### 1. **Desafío**: Fusiones Concurrentes

**Problema**: Grupos de fusión adyacentes interferían entre sí.
**Solución**: Sistema de transformaciones simultáneas que opera sobre el estado original.

### 2. **Desafío**: Detección de Combos

**Problema**: Determinar el nivel de combo en fusiones en cascada.
**Solución**: Contador de combo que se incrementa en cada iteración de procesamiento.

### 3. **Desafío**: Eliminación de Mínimos Recursiva

**Problema**: La eliminación de mínimos podía generar nuevos máximos.
**Solución**: Verificación recursiva con `check_and_remove_minimum_blocks/5`.

### 4. **Desafío**: Sincronización de Animaciones

**Problema**: Coordinar efectos visuales con cambios de estado.
**Solución**: Sistema de delays con `async/await` y procesamiento secuencial.

### 5. **Desafío**: Análisis de Hints en Tiempo Real

**Problema**: Simular disparos sin afectar el estado actual.
**Solución**: Consultas Prolog independientes para cada columna con análisis de efectos.

### 6. **Desafío**: Donde generar Bloques Combinados

**Problema**: Decidir donde seran coloados los bloques luego de realizar combinaciones.
**Solución**: Tomamos por convención que la columna donde fue lanzado el bloque será la que absorba los demas bloques.

## Conclusiones

La implementación de M2 Blocks demuestra la potencia de combinar paradigmas declarativo (Prolog) e imperativo (React) para resolver problemas complejos. El resultado es un juego completamente funcional que:

- ✅ Implementa todas las reglas requeridas correctamente.
- ✅ Maneja casos complejos como fusiones simultáneas y efectos en cascada.
- ✅ Proporciona una experiencia de usuario rica con funcionalidades extra.
- ✅ Mantiene un código limpio y bien estructurado.
- ✅ Escala apropiadamente para valores altos.

La separación clara entre la lógica de juego (Prolog) y la presentación (React) permite mantener la complejidad bajo control mientras se desarrollan funcionalidades avanzadas como los boosters y el sistema de hints.
