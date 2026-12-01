-- Asigna a cada Don inicial el emblema de su afinidad elemental canónica.
update public.dones_catalogo d
set icono = case d.clave
  when 'elemental_brasa' then 'res://assets/art/UI/Elementos/Terarb.png'
  when 'elemental_manantial' then 'res://assets/art/UI/Elementos/Nayrel.png'
  when 'elemental_velo' then 'res://assets/art/UI/Elementos/Auvra.png'
  else d.icono
end,
actualizado_en = now()
where d.clave in ('elemental_brasa', 'elemental_manantial', 'elemental_velo');