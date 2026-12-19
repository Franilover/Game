-- La panadería funciona como comercio abastecido con producto terminado.
-- Elian organiza los pedidos y atiende el mostrador; ya no depende de una
-- rutina de horneado ni de una estación que no existe en el interior.

update public.personaje_game_rutinas
set
  clave = 'acomodar_pedidos_panaderia',
  actividad_clave = 'acomodar_pedidos',
  updated_at = now()
where id = '4e58f912-9756-4792-a401-e2d5a09d5ffb'::uuid
  and ubicacion_clave = 'panaderia'
  and actividad_clave = 'hornear_pan';
