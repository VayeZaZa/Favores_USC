import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_constants.dart';
import '../../config/app_theme.dart';
import '../../providers/favor_provider.dart';
import '../../services/auth_service.dart';
import '../../utils/favor_validators.dart';
import '../../widgets/selector_imagen.dart';
import '../widgets/campus_picker.dart';

/// Pantalla Crear Favor ajustada 100% a la maqueta visual (image5.jpeg)
class CrearFavorScreen extends ConsumerStatefulWidget {
  const CrearFavorScreen({super.key});

  @override
  ConsumerState<CrearFavorScreen> createState() => _CrearFavorScreenState();
}

class _CrearFavorScreenState extends ConsumerState<CrearFavorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _campoPagoKey = GlobalKey();
  final _tituloController = TextEditingController();
  final _descripcionController = TextEditingController();
  final _pagoController = TextEditingController(text: '1000');

  String _tipoSeleccionado = 'Objeto';
  String? _ubicacionSeleccionada;
  final List<ImagenSeleccionada> _imagenesSeleccionadas = [];
  bool _isLoading = false;

  static const Map<String, IconData> _iconosTipo = {
    'Objeto': Icons.shopping_bag_outlined,
    'Apuntes': Icons.description_outlined,
    'Domicilio': Icons.home_outlined,
    'Fotocopias / Impresiones': Icons.print_outlined,
    'Comida / Cafetería': Icons.lunch_dining_outlined,
    'Cuidar puesto / fila': Icons.groups_outlined,
    'Préstamo de materiales': Icons.architecture_outlined,
    'Explicación / Tutoría rápida': Icons.school_outlined,
    'Transporte / Acompañamiento': Icons.directions_walk_outlined,
    'Otro favor académico': Icons.more_horiz_rounded,
  };

  @override
  void dispose() {
    _tituloController.dispose();
    _descripcionController.dispose();
    _pagoController.dispose();
    super.dispose();
  }

  Future<void> _seleccionarImagen() async {
    if (_isLoading) return;
    if (_imagenesSeleccionadas.length >= AppConstants.maxFotosFavor) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solo se permiten máximo 3 fotos por favor.'),
          backgroundColor: AppTheme.warningColor,
        ),
      );
      return;
    }

    final imagen = await elegirImagen(context, titulo: 'Agregar foto al favor');
    if (imagen != null && mounted) {
      setState(() => _imagenesSeleccionadas.add(imagen));
    }
  }

  void _eliminarImagen(int index) {
    setState(() {
      _imagenesSeleccionadas.removeAt(index);
    });
  }

  void _confirmarUbicacion(String ubicacion) {
    setState(() => _ubicacionSeleccionada = ubicacion);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final campoPago = _campoPagoKey.currentContext;
      if (!mounted || campoPago == null) return;
      Scrollable.ensureVisible(
        campoPago,
        duration: const Duration(milliseconds: 230),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  Future<void> _publicarFavor() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    if (_ubicacionSeleccionada == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor selecciona una ubicación del campus.'),
        ),
      );
      return;
    }

    final currentUser = AuthService().currentUser;
    if (currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debes iniciar sesión para publicar.')),
      );
      return;
    }

    final pago = int.tryParse(_pagoController.text.trim()) ?? 0;

    setState(() => _isLoading = true);

    try {
      final favorService = ref.read(favorServiceProvider);
      await favorService.crearFavor(
        idAutor: currentUser.uid,
        titulo: _tituloController.text.trim(),
        tipo: _tipoSeleccionado,
        descripcion: _descripcionController.text.trim(),
        ubicacion: _ubicacionSeleccionada!,
        pago: pago,
        imagenes: List.of(_imagenesSeleccionadas),
      );

      if (mounted) {
        final feed = ref.read(favoresFeedProvider.notifier);
        if (ref.read(favoresFeedProvider).filtroTipo == 'Todos') {
          feed.cargarInicial();
        } else {
          feed.cambiarFiltro('Todos');
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Favor publicado con éxito en el campus!'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Color(0xFF1E293B)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Nuevo Favor',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Selector de Tipo de Favor (Tarjetas como en Maqueta image5.jpeg)
              const Text(
                '¿Qué tipo de favor buscas?',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tipo in _iconosTipo.entries)
                    _buildTipoCard(tipo.key, tipo.value),
                ],
              ),
              const SizedBox(height: 24),

              // 2. Título y descripción (Mockup image5.jpeg)
              const Text(
                'Título y descripción',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tituloController,
                decoration: InputDecoration(
                  hintText: switch (_tipoSeleccionado) {
                    'Objeto' => 'Ej: ¿Me prestas una calculadora?',
                    'Domicilio' =>
                      'Ej: Recoger un pedido en la plazoleta de comidas',
                    _ => 'Ej: Apuntes de Cálculo II',
                  },
                  hintStyle: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: BordeCampo(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: BordeCampo(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                validator: FavorValidators.titulo,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descripcionController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Describe detalladamente lo que necesitas...',
                  hintStyle: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 14,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.all(16),
                  border: BordeCampo(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: BordeCampo(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                validator: FavorValidators.descripcion,
              ),
              const SizedBox(height: 24),

              // 3. Fotos (Máximo 3) (Mockup image5.jpeg)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Fotos (Máximo 3)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  Text(
                    'Cámara · Galería · Biblioteca',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                children: [
                  for (int i = 0; i < 3; i++) ...[
                    if (i < _imagenesSeleccionadas.length)
                      Stack(
                        children: [
                          Container(
                            width: 90,
                            height: 90,
                            margin: const EdgeInsets.only(right: 12),
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: VistaImagenSeleccionada(
                              imagen: _imagenesSeleccionadas[i],
                              width: 90,
                              height: 90,
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 16,
                            child: InkWell(
                              onTap: () => _eliminarImagen(i),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      InkWell(
                        onTap: _seleccionarImagen,
                        child: Container(
                          width: 90,
                          height: 90,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: AppTheme.sombraSuave,
                          ),
                          child: const Icon(
                            Icons.add_a_photo_outlined,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 24),

              // 4. Ubicación Institucional (Mockup image5.jpeg & RNF04 Puntos fijos)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: AppTheme.sombraSuave,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ubicación Institucional',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 12),
                    CampusPicker(
                      punto: _ubicacionSeleccionada,
                      onChanged: _confirmarUbicacion,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 5. Valor Ofrecido (COP) (RF03)
              TextFormField(
                key: _campoPagoKey,
                controller: _pagoController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Pago ofrecido en COP (Mínimo \$1.000)',
                  prefixIcon: const Icon(
                    Icons.attach_money,
                    color: Colors.green,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: BordeCampo(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
                validator: FavorValidators.pago,
              ),
              const SizedBox(height: 30),

              // Botón Publicar Favor
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _publicarFavor,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _isLoading
                        ? const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 10),
                              Text('Publicando favor…'),
                            ],
                          )
                        : const Text(
                            'Publicar Favor',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTipoCard(String label, IconData icon) {
    final isSelected = _tipoSeleccionado == label;
    return InkWell(
      onTap: () => setState(() => _tipoSeleccionado = label),
      borderRadius: BorderRadius.circular(25),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(25),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? AppTheme.primaryColor.withValues(alpha: 0.22)
                  : Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? AppTheme.accentColor : const Color(0xFF475569),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF475569),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
