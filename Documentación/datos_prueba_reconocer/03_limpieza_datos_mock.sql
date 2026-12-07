-- Redshift DEV: borra los datos mock de 02_datos_mock_dominios.sql (personas 8100001-8200020 y lo que cuelga de ellas).
-- No toca las tablas ni otros datos. Tampoco borra cat_tipo_punto_interes (ENT_FIN y CAJ_ELE): son codigos
-- reales y la fila podria ser la clasificacion oficial; si se quiere quitar, hacerlo a mano.
DELETE FROM bdm_tempo.mat_info_punto_interes WHERE ubicacion_id BETWEEN 81000000 AND 82999999;
DELETE FROM bdm_tempo.mat_info_contactabilidad WHERE ubicacion_id BETWEEN 81000000 AND 82999999;
DELETE FROM bdm_tempo.mat_ubicacion_agregada WHERE info_basica BETWEEN 8100001 AND 8200020;
DELETE FROM bdm_tempo.mat_info_ubicacion WHERE info_basica BETWEEN 8100001 AND 8200020;
DELETE FROM bdm_tempo.mat_info_movilidad WHERE info_basica_id BETWEEN 8100001 AND 8200020;
DELETE FROM bdm_tempo.mat_info_actividad_economica WHERE info_basica_id BETWEEN 8100001 AND 8200020;
DELETE FROM bdm_tempo.mat_info_basica WHERE id BETWEEN 8100001 AND 8200020;
