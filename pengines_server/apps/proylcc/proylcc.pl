:- module(proylcc, 
    [  
        randomBlock/2,
        shoot/5    
    ]).

/**
 * randomBlock(+Grid, -Block)
 * Genera un bloque aleatorio para insertar en la grilla Grid.
 */
randomBlock(Grid, Block) :-
    maxInGrid(Grid, Max),
    rangeList(Max, List),
    random_member(Block, List).

/**
 * rangeList(+Max, -List)
 * Devuelve la lista de valores posibles a lanzar, respetando la tabla fija hasta 16384.
 */
rangeList(Max, List) :-
    range_list_by_table(Max, List0),
    get_minimum_to_remove(Max, Minimos),
    ( Minimos == none ->
        List = List0
    ;
        exclude({Minimos}/[X]>>member(X, Minimos), List0, List)
    ).

/**
 * range_list_by_table(+Max, -List)
 * Tabla fija de valores posibles según el máximo alcanzado.
 */
range_list_by_table(Max, [2,4])              :- Max =< 8, !.
range_list_by_table(16, [2,4,8])             :- !.
range_list_by_table(32, [2,4,8,16])          :- !.
range_list_by_table(64, [2,4,8,16,32])       :- !.
range_list_by_table(Max, [2,4,8,16,32,64])   :- Max =< 512, !.
range_list_by_table(1024, [4,8,16,32,64,128])    :- !.
range_list_by_table(2048, [8,16,32,64,128,256])  :- !.
range_list_by_table(Max, [16,32,64,128,256,512]) :- Max >= 4096, Max =< 8192, !.
range_list_by_table(16384, [32,64,128,256,512,1024]) :- !.
range_list_by_table(Max, List) :-
    % A partir de 16385 se genera automáticamente desde 2^n-9 hasta 2^n-4 donde n es el exponente del valor maximo de la grilla
    Max > 16384,
    base2_log(Max, Exp),
    MinExp is max(1, Exp - 9),
    MaxExp is Exp - 4,
    findall(Value, (between(MinExp, MaxExp, N), Value is 2 ** N), List).

/**
 * get_minimum_to_remove(+NewMax, -MinToRemove)
 * Hasta 16384 usa los valores fijos de la tabla.
 * Desde 16385 en adelante aplica Min = 2^(log2(Max) - 10)
 */
get_minimum_to_remove(Max, none) :- Max =< 512, !.
get_minimum_to_remove(1024, [2])    :- !.
get_minimum_to_remove(2048, [4])    :- !.
get_minimum_to_remove(4096, [8])    :- !.
get_minimum_to_remove(8192, [8])    :- !.
get_minimum_to_remove(16384, [16])  :- !.
get_minimum_to_remove(Max, [Min]) :-
    Max > 16384,
    base2_log(Max, Exp),
    Offset is Exp - 10,
    Offset >= 1,
    Min is 2 ** Offset.
get_minimum_to_remove(Max, none) :-
    Max > 16384,
    base2_log(Max, Exp),
    Offset is Exp - 10,
    Offset < 1.

/**
 * maxInGrid(+Grid, -Max)
 * Encuentra el valor máximo en la grilla Grid, ignorando las celdas vacías representadas por -.
 * Si no hay celdas con valores, Max será 0.
 */
maxInGrid(Grid, Max) :-
    exclude(=(-), [0 | Grid], NonEmptyCells),
    max_list(NonEmptyCells, Max).

/**
 * position(+List, +Pos, -X)
 * Encuentra el elemento en la posición Pos de la lista List. 
 * La posición comienza en 0. Si Pos es 0, devuelve el primer elemento de la lista.
 */
position([X | _], 0, X) :- !.
position([_ | Xs], Pos, X) :-
    BeforePos is Pos - 1,
    position(Xs, BeforePos, X).

/**
 * shoot(+Block, +Column, +Grid, +NumOfColumns, -Effects) 
 * Dispara un bloque, procesa fusiones, gravedad y eliminación de bloques mínimos.
 */
shoot(Block, Column, Grid, NumOfColumns, Effects) :-
    % Asegurar que hay espacio
    column_has_space(Grid, Column, NumOfColumns),
    % Intentar insertar el bloque
    insert_block(Block, Column, Grid, NumOfColumns, GridWithBlock),
    % Crear efecto de inserción visible
    InsertEffect = effect(GridWithBlock, [inserted(Block, Column)]),
    % Procesar fusiones y gravedad
    (   process_all_merges_and_gravity(GridWithBlock, NumOfColumns, Column, [InsertEffect], 1, InitialEffects),
        get_final_grid_from_effects(InitialEffects, GridAfterInitialMerges),
        check_and_remove_minimum_blocks(Grid, GridAfterInitialMerges, NumOfColumns, GridAfterRemoval, RemovalEffects),
        (   RemovalEffects \= [] ->
            apply_gravity_with_effect(GridAfterRemoval, NumOfColumns, GridAfterGravity, GravityEffect),
            process_all_merges_and_gravity(GridAfterGravity, NumOfColumns, Column, [], 1, PostRemovalEffects),
            append([InitialEffects, RemovalEffects, GravityEffect, PostRemovalEffects], EffectsList),
            flatten(EffectsList, Effects0)
        ;
            Effects0 = InitialEffects
        )
    ->  Effects = Effects0
    ;   % Si todo falló (algo rompió lógica interna), al menos devolver el efecto de inserción
        Effects = [InsertEffect]
    ).

/**
 * process_all_merges_and_gravity(+Grid, +NumOfColumns, +ShootColumn, +AccEffects, +ComboLevel, -FinalEffects)
 * Procesa todas las fusiones posibles y aplica gravedad al final con contador de combo.
 */
process_all_merges_and_gravity(Grid, NumOfColumns, ShootColumn, AccEffects, ComboLevel, FinalEffects) :-
    find_all_possible_merges(Grid, NumOfColumns, AllMerges),
    ( AllMerges = [] ->
        % No hay más fusiones, aplicar gravedad final
        apply_gravity_with_effect(Grid, NumOfColumns, _FinalGrid, GravityEffect),
        append(AccEffects, GravityEffect, FinalEffects)
    ;
        % Hay fusiones, procesarlas todas simultáneamente
        process_simultaneous_merges(Grid, AllMerges, NumOfColumns, ShootColumn, ComboLevel, MergedGrid, MergeEffects),
        append(AccEffects, MergeEffects, NewAccEffects),
        % Aplicar gravedad después de las fusiones
        apply_gravity_with_effect(MergedGrid, NumOfColumns, GravityGrid, GravityEffect),
        append(NewAccEffects, GravityEffect, GravityAccEffects),
        % Continuar buscando más fusiones con combo incrementado
        NextComboLevel is ComboLevel + 1,
        process_all_merges_and_gravity(GravityGrid, NumOfColumns, ShootColumn, GravityAccEffects, NextComboLevel, FinalEffects)
    ).

/**
 * check_and_remove_minimum_blocks(+OldGrid, +NewGrid, +NumOfColumns, -FinalGrid, -RemovalEffects)
 * Verifica si se ha desbloqueado un nuevo máximo y elimina los bloques mínimos correspondientes.
 * También verifica si después de la eliminación se pueden generar nuevos máximos.
 */
check_and_remove_minimum_blocks(OldGrid, NewGrid, NumOfColumns, FinalGrid, AllEffects) :-
    catch((
        maxInGrid(OldGrid, OldMax),
        maxInGrid(NewGrid, NewMax),
        ( NewMax > OldMax ->
            % Obtener todos los máximos intermedios desbloqueados
            base2_log(OldMax, OldExp),
            base2_log(NewMax, NewExp),
            findall(IntermediateMax, (
                Start is OldExp + 1,
                between(Start, NewExp, Exp),
                IntermediateMax is 2 ** Exp
            ), IntermediateMaxima),
            % Procesar cada nuevo máximo desbloqueado de manera acumulativa
            process_maximum_chain(NewGrid, NumOfColumns, IntermediateMaxima, NewGridAfterAll, RemovalEffects),
            % Agregar efecto de nuevo máximo principal
            NewMaxEffect = effect(NewGrid, [newMaximum(NewMax, OldMax)]),
            FinalGrid = NewGridAfterAll,
            AllEffects = [NewMaxEffect | RemovalEffects]
        ;
            AllEffects = [],
            FinalGrid = NewGrid
        )
    ), Error, (
        format('ERROR atrapado en check_and_remove_minimum_blocks: ~w~n', [Error]),
        FinalGrid = NewGrid,
        AllEffects = []
    )).

process_maximum_chain(Grid, _NumOfColumns, [], Grid, []) :- !.
process_maximum_chain(Grid, NumOfColumns, [Max | Rest], FinalGrid, AllEffects) :-
    get_minimum_to_remove(Max, MinValues),
    ( MinValues \= none ->
        remove_all_minimum_blocks(Grid, MinValues, TempGrid, Indices),
        % Siempre crear el efecto, aunque Indices esté vacío
        Effect = effect(TempGrid, [removedMinimum(MinValues, Indices)])
    ;
        Effect = none,
        TempGrid = Grid
    ),
    process_maximum_chain(TempGrid, NumOfColumns, Rest, FinalGrid, RestEffects),
    ( Effect == none ->
        AllEffects = RestEffects
    ;
        AllEffects = [Effect | RestEffects]
    ).

/**
 * remove_all_minimum_blocks(+Grid, +MinValuesList, -NewGrid, -AllRemovedIndices)
 * Elimina todos los bloques que coincidan con cualquier valor de la lista MinValuesList.
 */
remove_all_minimum_blocks(Grid, MinValuesList, NewGrid, AllRemovedIndices) :-
    collect_all_indices_to_remove(Grid, MinValuesList, AllRemovedIndices),
    clear_indices(Grid, AllRemovedIndices, NewGrid).

/**
 * collect_all_indices_to_remove(+Grid, +ValuesList, -AllIndices)
 * Recolecta todos los índices que contienen cualquiera de los valores en la lista.
 */
collect_all_indices_to_remove(Grid, ValuesList, AllIndices) :-
    collect_indices_for_values(Grid, ValuesList, [], AllIndices).

/**
 * collect_indices_for_values(+Grid, +ValuesList, +Acc, -AllIndices)
 * Función auxiliar que recolecta índices para cada valor en la lista.
 */
collect_indices_for_values(_Grid, [], Acc, Acc).
collect_indices_for_values(Grid, [Value | RestValues], Acc, AllIndices) :-
    find_all_indices_with_value(Grid, Value, IndicesForValue),
    append(Acc, IndicesForValue, NewAcc),
    collect_indices_for_values(Grid, RestValues, NewAcc, AllIndices).

/**
 * find_all_indices_with_value(+Grid, +Value, -Indices)
 * Encuentra todos los índices en la grilla que contienen el valor especificado.
 */
find_all_indices_with_value(Grid, Value, Indices) :-
    length(Grid, GridSize),
    MaxIndex is GridSize - 1,
    find_indices_helper(Grid, Value, 0, MaxIndex, [], Indices).

/**
 * find_indices_helper(+Grid, +Value, +CurrentIndex, +MaxIndex, +Acc, -Indices)
 * Función auxiliar recursiva para encontrar todos los índices con un valor específico.
 */
find_indices_helper(_Grid, _Value, CurrentIndex, MaxIndex, Acc, Acc) :-
    CurrentIndex > MaxIndex, !.
find_indices_helper(Grid, Value, CurrentIndex, MaxIndex, Acc, Indices) :-
    CurrentIndex =< MaxIndex,
    position(Grid, CurrentIndex, CellValue),
    ( CellValue == Value ->
        NewAcc = [CurrentIndex | Acc]
    ;
        NewAcc = Acc
    ),
    NextIndex is CurrentIndex + 1,
    find_indices_helper(Grid, Value, NextIndex, MaxIndex, NewAcc, Indices).

/**
 * get_final_grid_from_effects(+Effects, -FinalGrid)
 * Extrae la grilla final del último efecto en la lista.
 */
get_final_grid_from_effects(Effects, FinalGrid) :-
    reverse(Effects, [effect(FinalGrid, _) | _]).

/**
 * find_all_possible_merges(+Grid, +NumOfColumns, -AllMerges)
 * Encuentra todos los grupos de fusión posibles en la grilla.
 */
find_all_possible_merges(Grid, NumOfColumns, AllMerges) :-
    length(Grid, TotalCells),
    MaxIndex is TotalCells - 1,
    find_merges_from_index(Grid, NumOfColumns, 0, MaxIndex, [], AllMerges).

find_merges_from_index(_Grid, _NumOfColumns, Index, MaxIndex, Acc, Acc) :-
    Index > MaxIndex, !.
find_merges_from_index(Grid, NumOfColumns, Index, MaxIndex, Acc, AllMerges) :-
    Index =< MaxIndex,
    position(Grid, Index, Value),
    ( Value \= (-) ->
        find_merge_group(Grid, NumOfColumns, Index, Value, [], MergeGroup),
        ( length(MergeGroup, L), L > 1 ->
            sort(MergeGroup, SortedGroup),
            ( \+ member(SortedGroup, Acc) ->
                NewAcc = [SortedGroup | Acc]
            ;
                NewAcc = Acc
            )
        ;
            NewAcc = Acc
        )
    ;
        NewAcc = Acc
    ),
    NextIndex is Index + 1,
    find_merges_from_index(Grid, NumOfColumns, NextIndex, MaxIndex, NewAcc, AllMerges).

/**
 * find_merge_group(+Grid, +NumOfColumns, +Index, +Value, +Visited, -MergeGroup)
 * Encuentra todos los índices conectados con el mismo valor usando flood fill.
 */
find_merge_group(_Grid, _NumOfColumns, Index, _Value, Visited, MergeGroup) :-
    member(Index, Visited), !,
    MergeGroup = [].
find_merge_group(Grid, NumOfColumns, Index, Value, Visited, MergeGroup) :-
    \+ member(Index, Visited),
    position(Grid, Index, CellValue),
    ( CellValue == Value ->
        NewVisited = [Index | Visited],
        findall(AdjIndex, adjacent_index(Grid, Index, NumOfColumns, AdjIndex), Adjacent),
        find_merge_group_list(Grid, NumOfColumns, Adjacent, Value, NewVisited, RestGroups),
        append([Index], RestGroups, MergeGroup)
    ;
        MergeGroup = []
    ).

find_merge_group_list(_Grid, _NumOfColumns, [], _Value, _Visited, []).
find_merge_group_list(Grid, NumOfColumns, [Index | Rest], Value, Visited, AllGroups) :-
    find_merge_group(Grid, NumOfColumns, Index, Value, Visited, Group1),
    append(Visited, Group1, NewVisited),
    find_merge_group_list(Grid, NumOfColumns, Rest, Value, NewVisited, Group2),
    append(Group1, Group2, AllGroups).

/**
 * process_simultaneous_merges(+Grid, +AllMerges, +NumOfColumns, +ShootColumn, +ComboLevel, -FinalGrid, -Effects)
 * Procesa todas las fusiones simultáneamente sobre la misma grilla con nivel de combo.
 */
process_simultaneous_merges(Grid, AllMerges, NumOfColumns, ShootColumn, ComboLevel, FinalGrid, Effects) :-
    % Preparar todas las transformaciones
    prepare_all_merge_transformations(Grid, AllMerges, NumOfColumns, ShootColumn, Transformations),
    % Aplicar todas las transformaciones simultáneamente
    apply_all_transformations(Grid, Transformations, FinalGrid),
    % Crear los efectos con nivel de combo
    create_merge_effects(FinalGrid, Transformations, ComboLevel, Effects).

/**
 * prepare_all_merge_transformations(+Grid, +AllMerges, +NumOfColumns, +ShootColumn, -Transformations)
 * Prepara todas las transformaciones de fusión basadas en el estado original de la grilla.
 */
prepare_all_merge_transformations(_Grid, [], _NumOfColumns, _ShootColumn, []).
prepare_all_merge_transformations(Grid, [MergeGroup | RestMerges], NumOfColumns, ShootColumn, [Transform | RestTransforms]) :-
    MergeGroup = [FirstIndex | _],
    position(Grid, FirstIndex, Value),
    length(MergeGroup, GroupSize),
    base2_log(Value, Exp),
    NewExp is Exp + GroupSize - 1,
    NewValue is 2 ** NewExp,
    % Buscar el índice en la columna de disparo, si existe en el grupo
    find_merge_index_in_shoot_column(MergeGroup, NumOfColumns, ShootColumn, MergeIndex),
    % Crear la transformación
    delete(MergeGroup, MergeIndex, ClearIndices),
    Transform = transform(MergeIndex, NewValue, ClearIndices),
    prepare_all_merge_transformations(Grid, RestMerges, NumOfColumns, ShootColumn, RestTransforms).

/**
 * apply_all_transformations(+Grid, +Transformations, -FinalGrid)
 * Aplica todas las transformaciones simultáneamente sobre la grilla original.
 */
apply_all_transformations(Grid, Transformations, FinalGrid) :-
    % Primero, limpiar todos los índices que serán eliminados
    collect_clear_indices(Transformations, AllClearIndices),
    clear_indices(Grid, AllClearIndices, ClearedGrid),
    % Luego, colocar todos los nuevos valores
    apply_new_values(ClearedGrid, Transformations, FinalGrid).

/**
 * collect_clear_indices(+Transformations, -AllClearIndices)
 * Recolecta todos los índices que deben ser limpiados.
 */
collect_clear_indices([], []).
collect_clear_indices([transform(_, _, ClearIndices) | Rest], AllClearIndices) :-
    collect_clear_indices(Rest, RestClearIndices),
    append(ClearIndices, RestClearIndices, AllClearIndices).

/**
 * apply_new_values(+Grid, +Transformations, -FinalGrid)
 * Aplica todos los nuevos valores a la grilla.
 */
apply_new_values(Grid, [], Grid).
apply_new_values(Grid, [transform(Index, NewValue, _) | Rest], FinalGrid) :-
    replace(Grid, Index, NewValue, TempGrid),
    apply_new_values(TempGrid, Rest, FinalGrid).

/**
 * create_merge_effects(+FinalGrid, +Transformations, +ComboLevel, -Effects)
 * Crea los efectos de fusión para cada transformación con nivel de combo.
 */
create_merge_effects(_FinalGrid, [], _ComboLevel, []).
create_merge_effects(FinalGrid, [transform(MergeIndex, NewValue, _ClearIndices) | Rest], ComboLevel, [Effect | RestEffects]) :-
    Effect = effect(FinalGrid, [newBlock(NewValue, MergeIndex, ComboLevel)]),
    create_merge_effects(FinalGrid, Rest, ComboLevel, RestEffects).

/**
 * find_merge_index_in_shoot_column(+MergeGroup, +NumOfColumns, +ShootColumn, -MergeIndex)
 * Encuentra el índice del grupo de fusión que está en la columna de disparo.
 * Si no hay ninguno en esa columna, usa el índice más pequeño.
 */
find_merge_index_in_shoot_column(MergeGroup, NumOfColumns, ShootColumn, MergeIndex) :-
    % Buscar índices en la columna de disparo
    include(is_in_column(NumOfColumns, ShootColumn), MergeGroup, ColumnIndices),
    ( ColumnIndices \= [] ->
        % Hay al menos un índice en la columna de disparo, usar el más arriba
        min_list(ColumnIndices, MergeIndex)
    ;
        % No hay ningún índice en la columna de disparo, usar el más pequeño del grupo
        min_list(MergeGroup, MergeIndex)
    ).

/**
 * is_in_column(+NumOfColumns, +Column, +Index)
 * Verifica si el índice está en la columna especificada.
 */
is_in_column(NumOfColumns, Column, Index) :-
    IndexColumn is Index mod NumOfColumns,
    IndexColumn =:= Column - 1.  % Column está en base 1, Index en base 0

/**
 * column_has_space(+Grid, +Column, +NumOfColumns)
 * Verifica si la columna tiene al menos un espacio vacío.
 */
column_has_space(Grid, Column, NumOfColumns) :-
    length(Grid, GridSize),
    NumOfRows is GridSize // NumOfColumns,
    column_has_space_helper(Grid, Column, NumOfColumns, NumOfRows, 0).

column_has_space_helper(Grid, Column, NumOfColumns, NumOfRows, Row) :-
    Row < NumOfRows,
    ActualPosition is (Row * NumOfColumns + Column) - 1,
    position(Grid, ActualPosition, Cell),
    ( Cell = - -> 
        true  % Encontró espacio vacío
    ; 
        NextRow is Row + 1,
        column_has_space_helper(Grid, Column, NumOfColumns, NumOfRows, NextRow)
    ).

/**
 * insert_block(+Block, +Column, +Grid, +NumOfColumns, -NewGrid)
 * Inserta el bloque Block en la columna Column de la grilla Grid. 
 * Devuelve la nueva grilla NewGrid y el índice Index donde se insertó el bloque.
 * Falla si no hay espacio disponible en la columna.
 */
insert_block(Block, Column, Grid, NumOfColumns, NewGrid) :-
    find_empty_rows(0, Column, Grid, NumOfColumns, EmptyRow),
    Index is EmptyRow * NumOfColumns + Column - 1,
    replace(Grid, Index, Block, NewGrid).

/**
 * find_empty_rows(+Row, +Column, +Grid, +NumOfColumns, -EmptyRow)
 * Encuentra la primera fila vacía en la columna especificada de la grilla Grid.
 * Devuelve la fila EmptyRow donde se puede insertar un nuevo bloque.
 */
find_empty_rows(Row, Column, Grid, NumOfColumns, EmptyRow) :-
    ActualPosition is (Row * NumOfColumns + Column) - 1,
    % Verificar que la posición esté dentro de los límites de la grilla
    length(Grid, GridSize),
    ActualPosition < GridSize,
    position(Grid, ActualPosition, Cell),
    Cell = -,
    EmptyRow = Row, !.
find_empty_rows(Row, Column, Grid, NumOfColumns, EmptyRow) :-
    NextRow is Row + 1,
    ActualPosition is (NextRow * NumOfColumns + Column) - 1,
    length(Grid, GridSize),
    % Verificar que aún estemos dentro de los límites antes de continuar
    ActualPosition < GridSize,
    find_empty_rows(NextRow, Column, Grid, NumOfColumns, EmptyRow).

/**
 * replace(+List, +Index, +Value, -NewList)
 * Reemplaza el elemento en la posición Index de la lista List con el Value.
 * Devuelve la nueva lista NewList.
 */
replace([_H | T], 0 , X, [X | T]) :- !.
replace([H | T], N, X, [H | R]) :-
    N > 0,
    N1 is N - 1,
    replace(T, N1, X, R).

/**
 * adjacent_index(+Grid, +Index, +NumOfColumns, -AdjIndex)
 * Devuelve un índice adyacente (arriba, abajo, izquierda, derecha), controlando los límites.
 */
adjacent_index(Grid, Index, NumOfColumns, AdjIndex) :-
    length(Grid, GridSize),
    Row is Index // NumOfColumns,
    Col is Index mod NumOfColumns,
    (
        (NewRow is Row - 1, NewRow >= 0,
         Adj is (NewRow * NumOfColumns) + Col,
         Adj < GridSize, AdjIndex = Adj)
    ;
        (NewRow is Row + 1,
         Adj is (NewRow * NumOfColumns) + Col,
         Adj < GridSize, AdjIndex = Adj)
    ;
        (NewCol is Col - 1, NewCol >= 0,
         Adj is (Row * NumOfColumns) + NewCol,
         Adj < GridSize, AdjIndex = Adj)
    ;
        (NewCol is Col + 1, NewCol < NumOfColumns,
         Adj is (Row * NumOfColumns) + NewCol,
         Adj < GridSize, AdjIndex = Adj)
    ).

/**
 * find_merge_indices(+Grid, +Index, +NumOfColumns, +Value, -Indices)
 * Devuelve los índices adyacentes a Index donde hay bloques con el mismo valor.
 */
find_merge_indices(Grid, Index, NumOfColumns, Value, MergeIndices) :-
    findall(I, (
        adjacent_index(Grid, Index, NumOfColumns, I),
        position(Grid, I, V),
        V == Value
    ), MergeIndices).

/**
 * clear_indices(+Grid, +Indices, -NewGrid)
 * Reemplaza las celdas en los índices dados por '-'.
 */
clear_indices(Grid, [], Grid).
clear_indices(Grid, [I | Is], NewGrid) :-
    replace(Grid, I, -, TempGrid),
    clear_indices(TempGrid, Is, NewGrid).

% base2_log(+Value, -Exponent)
base2_log(Value, Exp) :-
    Value > 0,
    log(Value) / log(2) =:= round(log(Value) / log(2)),
    Exp is round(log(Value) / log(2)).

% ======================== FUNCIONES DE GRAVEDAD ========================

/**
 * apply_gravity(+Grid, +NumOfColumns, -NewGrid)
 * Aplica gravedad hacia arriba a toda la grilla.
 * Los bloques suben para llenar espacios vacíos (representados por -).
 */
apply_gravity(Grid, NumOfColumns, NewGrid) :-
    length(Grid, TotalCells),
    NumOfRows is TotalCells // NumOfColumns,
    apply_gravity_all_columns(Grid, NumOfColumns, NumOfRows, 0, NewGrid).

/**
 * apply_gravity_all_columns(+Grid, +NumOfColumns, +NumOfRows, +CurrentCol, -NewGrid)
 * Aplica gravedad a todas las columnas, una por una.
 */
apply_gravity_all_columns(Grid, NumOfColumns, _NumOfRows, CurrentCol, Grid) :-
    CurrentCol >= NumOfColumns, !.
apply_gravity_all_columns(Grid, NumOfColumns, NumOfRows, CurrentCol, NewGrid) :-
    CurrentCol < NumOfColumns,
    apply_gravity_column(Grid, NumOfColumns, NumOfRows, CurrentCol, TempGrid),
    NextCol is CurrentCol + 1,
    apply_gravity_all_columns(TempGrid, NumOfColumns, NumOfRows, NextCol, NewGrid).

/**
 * apply_gravity_column(+Grid, +NumOfColumns, +NumOfRows, +Column, -NewGrid)
 * Aplica gravedad hacia arriba a una columna específica.
 */
apply_gravity_column(Grid, NumOfColumns, NumOfRows, Column, NewGrid) :-
    extract_column(Grid, NumOfColumns, NumOfRows, Column, ColumnValues),
    apply_gravity_to_list(ColumnValues, GravityColumn),
    replace_column(Grid, NumOfColumns, NumOfRows, Column, GravityColumn, NewGrid).

/**
 * extract_column(+Grid, +NumOfColumns, +NumOfRows, +Column, -ColumnValues)
 * Extrae los valores de una columna específica de la grilla.
 */
extract_column(Grid, NumOfColumns, NumOfRows, Column, ColumnValues) :-
    extract_column_helper(Grid, NumOfColumns, NumOfRows, Column, 0, ColumnValues).

extract_column_helper(_Grid, _NumOfColumns, NumOfRows, _Column, Row, []) :-
    Row >= NumOfRows, !.
extract_column_helper(Grid, NumOfColumns, NumOfRows, Column, Row, [Value | Rest]) :-
    Row < NumOfRows,
    Index is Row * NumOfColumns + Column,
    position(Grid, Index, Value),
    NextRow is Row + 1,
    extract_column_helper(Grid, NumOfColumns, NumOfRows, Column, NextRow, Rest).

/**
 * apply_gravity_to_list(+List, -GravityList)
 * Aplica gravedad a una lista: mueve todos los valores no vacíos (-) hacia arriba.
 */
apply_gravity_to_list(List, GravityList) :-
    exclude(=(-), List, NonEmptyValues),
    length(List, TotalLength),
    length(NonEmptyValues, NonEmptyLength),
    EmptyLength is TotalLength - NonEmptyLength,
    length(EmptySpaces, EmptyLength),
    maplist(=(-), EmptySpaces),
    append(NonEmptyValues, EmptySpaces, GravityList).

/**
 * replace_column(+Grid, +NumOfColumns, +NumOfRows, +Column, +NewColumnValues, -NewGrid)
 * Reemplaza una columna completa en la grilla con nuevos valores.
 */
replace_column(Grid, NumOfColumns, NumOfRows, Column, NewColumnValues, NewGrid) :-
    replace_column_helper(Grid, NumOfColumns, NumOfRows, Column, NewColumnValues, 0, NewGrid).

replace_column_helper(Grid, _NumOfColumns, NumOfRows, _Column, _NewColumnValues, Row, Grid) :-
    Row >= NumOfRows, !.
replace_column_helper(Grid, NumOfColumns, NumOfRows, Column, [Value | RestValues], Row, NewGrid) :-
    Row < NumOfRows,
    Index is Row * NumOfColumns + Column,
    replace(Grid, Index, Value, TempGrid),
    NextRow is Row + 1,
    replace_column_helper(TempGrid, NumOfColumns, NumOfRows, Column, RestValues, NextRow, NewGrid).

/**
 * apply_gravity_with_effect(+Grid, +NumOfColumns, -NewGrid, -GravityEffect)
 * Aplica gravedad y devuelve el efecto para mostrar la animación.
 */
apply_gravity_with_effect(Grid, NumOfColumns, NewGrid, GravityEffect) :-
    apply_gravity(Grid, NumOfColumns, NewGrid),
    ( Grid = NewGrid -> 
        GravityEffect = [] 
    ; 
        GravityEffect = [effect(NewGrid, [gravity])]
    ).
