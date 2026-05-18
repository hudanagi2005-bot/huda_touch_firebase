import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
import 'login_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppProvider()..initApp(),
      child: const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: AuthWrapper(),
      ),
    ),
  );
}

class Product {
  final String name, price, image, category, desc;
  int quantity;
  Product(
    this.name,
    this.price,
    this.image,
    this.category,
    this.desc, {
    this.quantity = 1,
  });

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    json['name'] ?? '',
    json['price'] ?? '',
    json['image'] ?? '',
    json['category'] ?? '',
    json['desc'] ?? '',
    quantity: json['quantity'] ?? 1,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'price': price,
    'image': image,
    'category': category,
    'desc': desc,
    'quantity': quantity,
  };
}

class AppProvider extends ChangeNotifier {
  List<Product> products = [];
  List<Product> cart = [];
  List<Product> favorites = [];
  bool isLoading = false;

  void initApp() async {
    listenToFavorites();
    await fetchProducts();
  }

  Future<void> fetchProducts() async {
    isLoading = true;
    notifyListeners();
    products.clear();
    try {
      await Future.delayed(const Duration(seconds: 4));
      var snapshot = await FirebaseFirestore.instance
          .collection('products')
          .get();
      for (var doc in snapshot.docs) {
        products.add(Product.fromJson(doc.data()));
      }
    } catch (e) {
      print(e);
    } finally {
      isLoading = false;
      notifyListeners();
    }
  } 

  
  Stream<List<Product>> getProductsStream(String type) {
    return FirebaseFirestore.instance
        .collection('products')
        .where('category', isEqualTo: type)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) => Product.fromJson(doc.data() as Map<String, dynamic>),
              )
              .toList(),
        );
  }

  void listenToFavorites() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('favorites')
        .snapshots()
        .listen((snapshot) {
          favorites = snapshot.docs
              .map((doc) => Product.fromJson(doc.data()))
              .toList();
          notifyListeners();
        });
  }

  
  void toggleFavorite(Product product, BuildContext context) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final favRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('favorites')
        .doc(product.name);
    bool isExist = favorites.any((item) => item.name == product.name);
    if (isExist) {
      favorites.removeWhere((i) => i.name == product.name);
      await favRef.delete();
      _showMsg(context, 'تمت الإزالة من مفضلاتك');
    } else {
      favorites.add(product);
      await favRef.set(product.toJson());
      _showMsg(context, 'تمت اضافته لمفضلاتك');
    }
    notifyListeners();
  }

  void addToCart(Product product, BuildContext context) {
    var existing = cart.where((item) => item.name == product.name);
    existing.isEmpty ? cart.add(product) : existing.first.quantity++;
    _showMsg(context, 'تمت إضافتها إلى حقيبتكِ');
    notifyListeners();
  }

  void _showMsg(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          textAlign: TextAlign.right,
          style: const TextStyle(fontFamily: 'Tajawal'),
        ),
        backgroundColor: const Color(0xFFAD808A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
      ),
    );
  }

  void removeFromCart(Product p) {
    cart.remove(p);
    notifyListeners();
  }

  void clearCart() {
    cart.clear();
    notifyListeners();
  }

  void incrementQty(Product p) {
    p.quantity++;
    notifyListeners();
  }

  void decrementQty(Product p) {
    if (p.quantity > 1) {
      p.quantity--;
      notifyListeners();
    }
  }

  double get totalPrice {
    double total = 0;
    for (var item in cart) {
      total +=
          (double.tryParse(item.price.replaceAll(RegExp(r'[^0-9.]'), '')) ??
              0) *
          item.quantity;
    }
    return total;
  }
}

class MainPage extends StatefulWidget {
  const MainPage({super.key});
  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;
  final List<Widget> _pages = [
    const HomeDashboard(),
    const FavoritePage(),
    const CartPage(),
  ];

  @override
  Widget build(BuildContext context) {
    final cartCount = Provider.of<AppProvider>(context).cart.length;
    return Scaffold(
      body: _pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFFAD808A),
        unselectedItemColor: Colors.grey.shade400,
        type: BottomNavigationBarType.fixed,
        onTap: (index) => setState(() => _currentIndex = index),
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.grid_view_rounded),
            label: 'الأقسام',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.favorite_rounded),
            label: 'المفضلة',
          ),
          BottomNavigationBarItem(
            icon: Badge(
              label: Text('$cartCount'),
              isLabelVisible: cartCount > 0,
              backgroundColor: const Color(0xFF8E5D67),
              child: const Icon(Icons.shopping_bag_rounded),
            ),
            label: 'حقيبتكِ',
          ),
        ],
      ),
    );
  }
}

class HomeDashboard extends StatelessWidget {
  const HomeDashboard({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'لمسة هدى',
          style: TextStyle(
            color: Color(0xFF8E5D67),
            letterSpacing: 1.2,
            fontWeight: FontWeight.w300,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              height: 110,
              width: double.infinity,
              margin: const EdgeInsets.all(25),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFDE4E9), Color(0xFFF7D1D9)],
                ),
                borderRadius: BorderRadius.circular(35),
              ),
              child: const Center(
                child: Text(
                  'عالم الأناقة والجمال بين يديكِ',
                  style: TextStyle(color: Color(0xFF8E5D67), fontSize: 18),
                ),
              ),
            ),
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              padding: const EdgeInsets.all(25),
              mainAxisSpacing: 20,
              crossAxisSpacing: 20,
              children: [
                _cat(context, 'عطور', Icons.auto_awesome_rounded, 'Perfume'),
                _cat(
                  context,
                  'مكياج',
                  Icons.face_retouching_natural_rounded,
                  'Makeup',
                ),
                _cat(context, 'منتجات العناية', Icons.spa_rounded, 'Tools'),
                _cat(context, 'إكسسوارات', Icons.diamond_rounded, 'Acc'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _cat(BuildContext context, String t, IconData i, String type) =>
      InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (c) => ProductListPage(categoryTitle: t, type: type),
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0xFFF7D1D9)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(i, color: const Color(0xFFAD808A), size: 35),
              const SizedBox(height: 12),
              Text(t, style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      );
}

class _ProductCard extends StatefulWidget {
  final Product p;
  const _ProductCard({required this.p});
  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _pulse = Tween<double>(
      begin: 1.0,
      end: 1.3,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);
    bool isFav = provider.favorites.any((item) => item.name == widget.p.name);
    bool isFavoritePage =
        context.findAncestorWidgetOfExactType<FavoritePage>() != null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Hero(
                  tag: widget.p.name,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                    child: Image.network(
                      widget.p.image,
                      fit: BoxFit.contain,
                      width: double.infinity,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.broken_image,
                        color: Color(0xFFF7D1D9),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: ScaleTransition(
                    scale: _pulse,
                    child: IconButton(
                      icon: Icon(
                        isFav ? Icons.favorite : Icons.favorite_border,
                        color: const Color(0xFFAD808A),
                      ),
                      onPressed: () {
                        _ctrl.forward().then((_) => _ctrl.reverse());
                        provider.toggleFavorite(widget.p, context);
                      },
                    ),
                  ),
                ),
                if (isFavoritePage)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: IconButton(
                      icon: const Icon(
                        Icons.shopping_cart_outlined,
                        color: Color(0xFFAD808A),
                        size: 22,
                      ),
                      onPressed: () => provider.addToCart(widget.p, context),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text(
                  widget.p.name,
                  maxLines: 1,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Color(0xFF8E5D67),
                    fontFamily: 'Tajawal',
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.p.price,
                  style: const TextStyle(
                    color: Color(0xFFAD808A),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFEF0F2),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (c) => DetailsPage(product: widget.p),
                    ),
                  ),
                  child: const Text(
                    'التفاصيل',
                    style: TextStyle(
                      color: Color(0xFFAD808A),
                      fontSize: 11,
                      fontFamily: 'Tajawal',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DetailsPage extends StatelessWidget {
  final Product product;
  const DetailsPage({super.key, required this.product});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFFAD808A)),
      ),
      body: Column(
        children: [
          Hero(
            tag: product.name,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
              ),
              child: Image.network(
                product.image,
                height: 300,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.broken_image,
                  size: 100,
                  color: Color(0xFFF7D1D9),
                ),
              ),
            ),
          ),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(30),
              decoration: const BoxDecoration(
                color: Color(0xFFFDFBFC),
                borderRadius: BorderRadius.vertical(top: Radius.circular(40)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF8E5D67),
                        fontFamily: 'Tajawal',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product.price,
                      style: const TextStyle(
                        fontSize: 20,
                        color: Color(0xFFAD808A),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 25),
                    const Text(
                      'عن المنتج',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF8E5D67),
                        fontFamily: 'Tajawal',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      product.desc,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: Colors.grey,
                        height: 1.6,
                        fontSize: 15,
                        fontFamily: 'Tajawal',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(25),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFAD808A),
                minimumSize: const Size(double.infinity, 60),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                elevation: 0,
              ),
              onPressed: () => provider.addToCart(product, context),
              child: const Text(
                'إضافة للحقيبة',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontFamily: 'Tajawal',
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FavoritePage extends StatelessWidget {
  const FavoritePage({super.key});
  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);
    const Color titleColor = Color(0xFF8E5D67);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'مفضلتي',
          style: TextStyle(
            color: titleColor,
            fontWeight: FontWeight.bold,
            fontFamily: 'Tajawal',
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: provider.favorites.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.favorite_border,
                    size: 90,
                    color: Color(0xFFF7D1D9),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'مفصلتكِ فارغة يا جميلة',
                    style: TextStyle(
                      color: titleColor,
                      fontSize: 18,
                      fontFamily: 'Tajawal',
                    ),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFAD808A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: () => Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => const MainPage()),
                      (route) => false,
                    ),
                    child: const Text(
                      'ابدئي التسوق الآن أميرتي',
                      style: TextStyle(
                        color: Colors.white,
                        fontFamily: 'Tajawal',
                      ),
                    ),
                  ),
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: provider.favorites.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.62,
                crossAxisSpacing: 15,
                mainAxisSpacing: 15,
              ),
              itemBuilder: (context, i) =>
                  _ProductCard(p: provider.favorites[i]),
            ),
    );
  }
}

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  void _showDeleteConfirmation(BuildContext context, AppProvider provider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
        title: const Text(
          'تأكيد الحذف',
          textAlign: TextAlign.right,
          style: TextStyle(fontFamily: 'Tajawal'),
        ),
        content: const Text(
          'هل أنتِ متأكدة أنكِ تريدي حذف جميع مشترياتك؟',
          textAlign: TextAlign.right,
          style: TextStyle(fontFamily: 'Tajawal'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'إلغاء',
              style: TextStyle(color: Colors.grey, fontFamily: 'Tajawal'),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFAD808A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            onPressed: () {
              provider.clearCart();
              Navigator.pop(context);
            },
            child: const Text(
              'نعم، احذف',
              style: TextStyle(color: Colors.white, fontFamily: 'Tajawal'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);
    const Color mainColor = Color(0xFFAD808A);
    const Color titleColor = Color(0xFF8E5D67);

    if (provider.cart.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: const Text(
            'مشترياتي',
            style: TextStyle(
              color: titleColor,
              fontWeight: FontWeight.bold,
              fontFamily: 'Tajawal',
            ),
          ),
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.transparent,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.shopping_bag_outlined,
                size: 80,
                color: Color(0xFFF7D1D9),
              ),
              const SizedBox(height: 15),
              const Text(
                'حقيبتكِ فارغة حالياً',
                style: TextStyle(
                  color: titleColor,
                  fontSize: 18,
                  fontFamily: 'Tajawal',
                ),
              ),
              const SizedBox(height: 25),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: mainColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: () => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const MainPage()),
                  (route) => false,
                ),
                child: const Text(
                  'ابدئي التسوق الآن أميرتي',
                  style: TextStyle(color: Colors.white, fontFamily: 'Tajawal'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'مشترياتي',
          style: TextStyle(
            color: titleColor,
            fontWeight: FontWeight.bold,
            fontFamily: 'Tajawal',
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_rounded, color: mainColor),
            onPressed: () => _showDeleteConfirmation(context, provider),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: provider.cart.length,
              itemBuilder: (context, index) {
                final item = provider.cart[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 15),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDFBFC),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.network(
                          item.image,
                          width: 80,
                          height: 80,
                          fit: BoxFit.contain,
                        ),
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(
                                color: titleColor,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Tajawal',
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              item.price,
                              style: const TextStyle(
                                color: mainColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                InkWell(
                                  onTap: () => provider.decrementQty(item),
                                  child: const Icon(
                                    Icons.remove_circle_outline,
                                    color: mainColor,
                                    size: 22,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: Text(
                                    '${item.quantity}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: () => provider.incrementQty(item),
                                  child: const Icon(
                                    Icons.add_circle_outline,
                                    color: mainColor,
                                    size: 22,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => provider.removeFromCart(item),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.all(25),
            decoration: const BoxDecoration(
              color: Color(0xFFFFF0F3),
              borderRadius: BorderRadius.vertical(top: Radius.circular(40)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'الإجمالي النهائـي',
                      style: TextStyle(
                        color: titleColor,
                        fontSize: 16,
                        fontFamily: 'Tajawal',
                      ),
                    ),
                    Text(
                      '${provider.totalPrice} YR',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: mainColor,
                        fontSize: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                InkWell(
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'سيصلكِ طلبكِ قريباً يا جميلة',
                          textAlign: TextAlign.right,
                          style: TextStyle(fontFamily: 'Tajawal'),
                        ),
                        backgroundColor: Color(0xFFAD808A),
                      ),
                    );
                    provider.clearCart();
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => const MainPage()),
                      (route) => false,
                    );
                  },
                  child: Container(
                    width: double.infinity,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFAD808A), Color(0xFF8E5D67)],
                      ),
                  
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(35),
                        bottomRight: Radius.circular(35),
                        topRight: Radius.circular(10),
                        bottomLeft: Radius.circular(10),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFAD808A).withOpacity(0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        "إتمام الطلب",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Tajawal',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ProductListPage extends StatelessWidget {
  final String categoryTitle;
  final String type;
  const ProductListPage({
    super.key,
    required this.categoryTitle,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context, listen: false);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          categoryTitle,
          style: const TextStyle(
            color: Color(0xFF8E5D67),
            fontFamily: 'Tajawal',
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: StreamBuilder<List<Product>>(
        stream: provider.getProductsStream(type),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFFAD808A)),
            );
          }

          final products = snapshot.data ?? [];

          if (products.isEmpty) {
            return const Center(
              child: Text(
                'لا توجد منتجات حالياً',
                style: TextStyle(fontFamily: 'Tajawal'),
              ),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.all(15),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.7,
              crossAxisSpacing: 15,
              mainAxisSpacing: 15,
            ),
            itemCount: products.length,
            itemBuilder: (context, index) => _ProductCard(p: products[index]),
          ); // إغلاق الـ GridView.builder
        },
      ), // إغلاق
    ); // إغلاق الـ StreamBuilder
  } // إغلاق دالة الـ build
} // إغلاق كلاس ProductListPage نهائياً (هذا القوس هو الأهم!)

class AuthWrapper extends StatelessWidget {
  // بداية الكلاس الجديد بشكل مستقل
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasData) {
          return const MainPage();
        }
        return const LoginPage();
      },
    );
  }
}
