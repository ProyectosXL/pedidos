--EXEC FU_PEDIDOS 78, 'GTARCO', 'GENERAL', '01', 97, '("XT5SBO04Z010137","1","CALZADOS","2")'

ALTER PROCEDURE [dbo].[FU_PEDIDOS]
(
    @SUCURSAL VARCHAR(20),
    @COD_CLIENT VARCHAR(50),
    @T_PEDIDO VARCHAR(10),
    @DEPOSITO VARCHAR(50),
    @TALON_PEDIDO VARCHAR(5),
    @cadena NVARCHAR(MAX)
)
AS
BEGIN
    -- Declarar variables
    DECLARE @ErrorMessage NVARCHAR(4000);
    DECLARE @PROXIMO VARCHAR(50);
    DECLARE @PUNTOVENTA VARCHAR(50);
    DECLARE @PROXDES VARCHAR(50);
    DECLARE @NUMPEDIDOTANGO VARCHAR(100);
    DECLARE @PROXDES_NUM INT;
    DECLARE @NUMPEDIDOTANGO_CIFRADO VARCHAR(8);
    DECLARE @PROXENC VARCHAR(50);
    DECLARE @CANTIDADPEDIDO INT;
    DECLARE @NUM_REGLON INT;

    BEGIN TRY
        BEGIN TRANSACTION;  -- Iniciar transacción

        -- Tomar el próximo número y el punto de venta del talonario 97
        SELECT @PROXIMO = PROXIMO, @PUNTOVENTA = SUCURSAL
        FROM GVA43
        WHERE TALONARIO = 97;

        -- Descifrar próximo número y convertirlo en variable
        SELECT @PROXDES = DBO.Fn_obtenerproximonumero(@PROXIMO);

        -- Número de pedido para cargar en Tango
        SET @NUMPEDIDOTANGO = @PUNTOVENTA + @PROXDES;

        -- Número de pedido para cifrar y actualizar tabla GVA43
        SET @PROXDES_NUM = CAST(@PROXDES AS INT) + 1;
        SET @NUMPEDIDOTANGO_CIFRADO = RIGHT('00000000' + CAST(@PROXDES_NUM AS VARCHAR(8)), 8);

        DECLARE @LogInicia VARCHAR(200);
        SET @LogInicia = 'inicia ' + @NUMPEDIDOTANGO;
        EXEC InsertLog @LogInicia;

        SELECT @PROXENC = DBO.Fn_encryptarproximonumero(@NUMPEDIDOTANGO_CIFRADO);

        -- Actualizar tabla con el próximo número
        UPDATE GVA43
        SET PROXIMO = @PROXENC, EXCLUSIVO = 0, COMPROBANTE_CREDITO = 0, USA_DESTINO_IMPRESION_EN_PDF = 0,
            WA_DE = 0, UTILIZA_FORMULARIO_GRAFICO = 0
        WHERE TALONARIO = @TALON_PEDIDO;

        /** AHORA SE CARGA EL PEDIDO **/
        /** ENCABEZADO **/
        SET DATEFORMAT YMD;

        INSERT INTO GVA21
        (
            CIRCUITO, COD_CLIENT, COD_SUCURS,
            COD_TRANSP, COD_VENDED, COMP_STK,
            COND_VTA, COTIZ, ESTADO,
            EXPORTADO, FECHA_APRU, FECHA_ENTR,
            FECHA_PEDI, LEYENDA_1, MON_CTE,
            N_LISTA, N_REMITO, NRO_PEDIDO,
            NRO_SUCURS, ORIGEN, PORC_DESC,
            REVISO_FAC, REVISO_PRE, REVISO_STK,
            TALONARIO, TALON_PED, TOTAL_PEDI,
            TIPO_ASIEN, ID_ASIENTO_MODELO_GV, TAL_PE_ORI,
            FECHA_INGRESO, FECHA_ULTIMA_MODIFICACION, ID_DIRECCION_ENTREGA,
            ES_PEDIDO_WEB, FECHA_O_COMP, WEB_ORDER_ID,
            TOTAL_DESC_TIENDA, PORCEN_DESC_TIENDA,
            HORA_INGRESO,
            ES_CLOUD,
            APLICA_DESCUENTO_CLIENTE,
            IMPORTE_DESCUENTO_CLIENTE,
            IMPORTE_DESCUENTO_GENERAL,
            IMPORTE_DESCUENTO_GENERAL_SIN_IMPUESTOS,
            IMPORTE_FLETE,
            IMPORTE_FLETE_SIN_IMPUESTOS,
            IMPORTE_INTERES,
            IMPORTE_INTERES_SIN_IMPUESTOS,
            IMPORTE_RECARGO_GENERAL,
            IMPORTE_RECARGO_GENERAL_SIN_IMPUESTOS,
            PORCENTAJE_DESCUENTO_CLIENTE,
            PORCENTAJE_FLETE,
            PORCENTAJE_INTERES,
            PORCENTAJE_RECARGO_GENERAL,
            TOTAL_EXENTO,
            ID_MONEDA
        )
        VALUES
        (
            1, @COD_CLIENT, @DEPOSITO,
            (SELECT COD_TRANSP FROM GVA14 WHERE COD_CLIENT = @COD_CLIENT),
            (SELECT COD_VENDED FROM GVA14 WHERE COD_CLIENT = @COD_CLIENT), 1,
            (SELECT COND_VTA FROM GVA14 WHERE COD_CLIENT = @COD_CLIENT), 1, 2,
            0, '1800-01-01', '1800-01-01',
            GETDATE(), 'PEDIDO ' + @T_PEDIDO, 1,
            (SELECT NRO_LISTA FROM GVA14 WHERE COD_CLIENT = @COD_CLIENT),
            '000000000000', ' ' + @NUMPEDIDOTANGO,
            0, 'E',
            (SELECT PORC_DESC FROM GVA14 WHERE COD_CLIENT = @COD_CLIENT),
            'A', 'A', 'A',
            0, @TALON_PEDIDO, 0,
            '', 3, 0,
            '1800-01-01', '1800-01-01',
            (SELECT TOP 1 ID_DIRECCION_ENTREGA FROM DIRECCION_ENTREGA WHERE COD_CLIENTE = @COD_CLIENT),
            0, '1800-01-01', 0,
            0, 0,
            (SELECT LEFT((CAST(CONVERT(TIME, GETDATE()) AS VARCHAR(8))), 2) +
                    SUBSTRING((CAST(CONVERT(TIME, GETDATE()) AS VARCHAR(8))), 4, 2) +
                    RIGHT((CAST(CONVERT(TIME, GETDATE()) AS VARCHAR(8))), 2)),
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            0,
            1
        );

        /** FIN ENCABEZADO **/
        DECLARE @LogMessage NVARCHAR(2000);
        SET @LogMessage = 'Iniciando inserción en GVA21: ' +
            'COD_CLIENT=' + @COD_CLIENT + ', ' +
            'DEPOSITO=' + @DEPOSITO + ', ' +
            'NUM_PEDIDO=' + @NUMPEDIDOTANGO + ', ' +
            'TALON_PEDIDO=' + @TALON_PEDIDO;
        EXEC InsertLog @LogMessage;

        DECLARE @LogCadena NVARCHAR(2000);
        SET @LogCadena = 'CADENA ' + @cadena;
        EXEC InsertLog @LogCadena;

        -- Asignar cantidadPedida según el prefijo de @COD_CLIENT
        SET @CANTIDADPEDIDO = CASE
            WHEN LEFT(@COD_CLIENT, 2) = 'MA' THEN 6
            ELSE 8
        END;

        SET @NUM_REGLON = 1;

        -- Limpiar la cadena y reemplazar caracteres
        SET @cadena = REPLACE(@cadena, '(', '');
        SET @cadena = REPLACE(@cadena, ')', '');
        -- NO quitar espacios: hay códigos con espacios internos (ej. kits 'HI VER 26-01E').
        -- Los espacios sobrantes se recortan por elemento (LTRIM/RTRIM) en el split.
        SET @cadena = REPLACE(@cadena, ',', ';');
        SET @cadena = REPLACE(@cadena, '"', '');

        -- Crear una tabla temporal para almacenar los resultados
        DECLARE @TablaTempFuPedidos TABLE (
            id INT IDENTITY(1,1) PRIMARY KEY,
            codArt VARCHAR(100),
            cantArt VARCHAR(100),
            rubro VARCHAR(100),
            stock VARCHAR(300)
        );

        -- Usar una CTE para numerar cada elemento
        ;WITH SplitCTE AS (
            SELECT Element, ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS RowNum
            FROM dbo.SplitString(@cadena, ';')
        )
        -- Insertar los resultados en la tabla temporal
        INSERT INTO @TablaTempFuPedidos
        SELECT
            MAX(CASE WHEN RowNum % 4 = 1 THEN LTRIM(RTRIM(Element)) END) AS codArt,
            MAX(CASE WHEN RowNum % 4 = 2 THEN LTRIM(RTRIM(Element)) END) AS cantArt,
            MAX(CASE WHEN RowNum % 4 = 3 THEN LTRIM(RTRIM(Element)) END) AS rubro,
            MAX(CASE WHEN RowNum % 4 = 0 THEN LTRIM(RTRIM(Element)) END) AS stock
        FROM (
            SELECT
                Element,
                ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS RowNum
            FROM dbo.SplitString(@cadena, ';')
        ) AS SplitCTE
        GROUP BY (RowNum - 1) / 4;

        -- Declarar cursor para recorrer la tabla temporal
        DECLARE @codArt VARCHAR(100),
                @cantArt VARCHAR(100),
                @rubro VARCHAR(100),
                @stock VARCHAR(100);

        DECLARE resultado_cursor CURSOR FOR
        SELECT codArt, cantArt, rubro, stock
        FROM @TablaTempFuPedidos;

        INSERT INTO fu_tabla_debbuger
        SELECT @NUMPEDIDOTANGO, GETDATE(), codArt, cantArt, rubro, stock
        FROM @TablaTempFuPedidos;

        -- Abrir el cursor
        OPEN resultado_cursor;

        -- Obtener la primera fila
        FETCH NEXT FROM resultado_cursor INTO @codArt, @cantArt, @rubro, @stock;

        DECLARE @LogFueraWhile NVARCHAR(MAX);
        SET @LogFueraWhile = 'fuera del while: codArt:' + @codArt + ' rubro:' + @rubro + ' stock:' + @stock + ' cant: ' + CAST(@cantArt AS NVARCHAR(10));
        EXEC InsertLog @LogFueraWhile;

        -- Recorrer todas las filas
        WHILE @@FETCH_STATUS = 0
        BEGIN
            DECLARE @LogEntroWhileP NVARCHAR(MAX);
            SET @LogEntroWhileP = 'entro while';
            EXEC InsertLog @LogEntroWhileP;

            DECLARE @LogEntroWhile NVARCHAR(MAX);
            SET @LogEntroWhile = 'entro while codArt:' + @codArt + ' rubro:' + @rubro + ' stock:' + @stock + ' cant: ' + CAST(@cantArt AS NVARCHAR(10));
            EXEC InsertLog @LogEntroWhile;

            -- Verificar y procesar datos
            IF EXISTS (SELECT 1 FROM STA03 WHERE COD_ARTICU = @codArt)
            BEGIN
                IF CAST(@cantArt AS INT) > 0
                BEGIN
                    IF @rubro != 'PACKAGING' AND CAST(@cantArt AS INT) > 15
                    BEGIN
                        SET @cantArt = '15';
                    END

                    DECLARE @cantSp INT;
                    SET @cantSp = CAST(@cantArt AS INT);

                    -- Encabezado del kit
                    EXEC SJ_PEDIDOS_DETALLE_SIMPLE_KIT_ENCABEZADO
                        @DEPOSITO, @NUMPEDIDOTANGO, @NUM_REGLON,
                        @codArt, @cantSp, @COD_CLIENT, @TALON_PEDIDO;

                    DECLARE @ULTREGLON INT = @NUM_REGLON;
                    SET @NUM_REGLON = @NUM_REGLON + 1;

                    -- Detalle del kit
                    DECLARE detalle_cursor CURSOR FOR
                    SELECT COD_INSUMO, CANTIDAD
                    FROM STA03
                    WHERE COD_ARTICU = @codArt;

                    -- Abrir el cursor para el detalle del kit
                    OPEN detalle_cursor;

                    -- Declarar variables para el cursor del detalle del kit
                    DECLARE @codInsumo VARCHAR(100);
                    DECLARE @cantidad INT;

                    -- Obtener la primera fila del cursor del detalle del kit
                    FETCH NEXT FROM detalle_cursor INTO @codInsumo, @cantidad;

                    -- Recorrer todas las filas del cursor del detalle del kit
                    WHILE @@FETCH_STATUS = 0
                    BEGIN
                        -- Procesar cada fila del detalle del kit
                        DECLARE @CANTART2 INT;
                        SET @CANTART2 = @cantidad * CAST(@cantArt AS INT);

                        -- Ejecutar procedimiento para el detalle del kit
                        EXEC SJ_PEDIDOS_DETALLE_SIMPLE_KIT
                            @DEPOSITO, @codArt, @codInsumo,
                            @CANTART2, @NUM_REGLON, @ULTREGLON,
                            @TALON_PEDIDO, @NUMPEDIDOTANGO, @COD_CLIENT;

                        SET @NUM_REGLON = @NUM_REGLON + 1;
                        FETCH NEXT FROM detalle_cursor INTO @codInsumo, @cantidad;
                    END;

                    -- Cerrar y liberar el cursor del detalle del kit
                    CLOSE detalle_cursor;
                    DEALLOCATE detalle_cursor;
                END
            END
            ELSE
            BEGIN
                IF CAST(@cantArt AS INT) > 0
                BEGIN
                    --IF @rubro != 'PACKAGING' AND CAST(@cantArt AS INT) > 15
                    --BEGIN
                    --    SET @cantArt = '15';
                    --END
                    --ELSE
                    IF @rubro = 'PACKAGING' AND CAST(@cantArt AS INT) > 100
                    BEGIN
                        SET @cantArt = '100';
                    END

                    IF CAST(@cantArt AS INT) > @stock
                    BEGIN
                        SET @cantArt = CAST(@stock AS VARCHAR(100));
                    END

                    DECLARE @cantSpD INT;
                    SET @cantSpD = CAST(@cantArt AS INT);

                    -- Función de cargar pedido detalle
                    EXEC SJ_PEDIDOS_DETALLE_SIMPLE
                        @DEPOSITO, @codArt, @cantSpD, @NUM_REGLON, @TALON_PEDIDO, @NUMPEDIDOTANGO, @COD_CLIENT;

                    SET @NUM_REGLON = @NUM_REGLON + 1;
                END
            END

            -- Obtener la siguiente fila
            FETCH NEXT FROM resultado_cursor INTO @codArt, @cantArt, @rubro, @stock;
        END;

        -- Cerrar y liberar el cursor
        CLOSE resultado_cursor;
        DEALLOCATE resultado_cursor;

        -- Total del pedido: componentes de kit (RENGL_PADR > 0) excluidos, el precio está en el renglón padre
        UPDATE A
        SET TOTAL_PEDI = ISNULL((
                SELECT SUM(B.CANT_PEDID * ISNULL(B.PRECIO, 0))
                FROM GVA03 B
                WHERE B.NRO_PEDIDO = A.NRO_PEDIDO
                  AND B.TALON_PED  = A.TALON_PED
                  AND ISNULL(B.RENGL_PADR, 0) = 0
            ), 0)
        FROM GVA21 A
        WHERE A.NRO_PEDIDO = ' ' + @NUMPEDIDOTANGO
          AND A.TALON_PED  = @TALON_PEDIDO;

        COMMIT TRANSACTION;  -- Confirmar transacción
        RETURN @NUMPEDIDOTANGO;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;  -- Revertir la transacción en caso de error

        SET @ErrorMessage = ERROR_MESSAGE();
        PRINT @ErrorMessage;
        EXEC InsertLog @ErrorMessage;
        THROW;
    END CATCH;
END;


