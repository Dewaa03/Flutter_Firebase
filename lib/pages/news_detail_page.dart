import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NewsDetailPage extends StatefulWidget {
  final Map<String, String> news;

  const NewsDetailPage({super.key, required this.news});

  @override
  State<NewsDetailPage> createState() => _NewsDetailPageState();
}

class _NewsDetailPageState extends State<NewsDetailPage> {
  final TextEditingController _commentController = TextEditingController();
  final User? user = FirebaseAuth.instance.currentUser;
  bool isSending = false; // Loading state saat kirim

  // --- FUNGSI KIRIM KOMENTAR ---
  Future<void> _sendComment() async {
    if (_commentController.text.trim().isEmpty) return;

    // Cek Login
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Silakan login untuk berkomentar")),
      );
      return;
    }

    setState(() => isSending = true);

    try {
      // 1. Ambil nama user
      String userName = 'Anonim';
      try {
        DocumentSnapshot userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user!.uid)
            .get();
        if (userDoc.exists) {
          userName = userDoc['name'] ?? 'Anonim';
        }
      } catch (e) {
        print("Gagal ambil nama user: $e"); // Debugging
      }

      // 2. Kirim ke Firestore
      await FirebaseFirestore.instance.collection('comments').add({
        'newsTitle': widget.news['title'],
        'text': _commentController.text.trim(),
        'userId': user!.uid,
        'userName': userName,
        'timestamp': FieldValue.serverTimestamp(),
      });

      print("Komentar Terkirim!"); // Debugging
      _commentController.clear();
      if (mounted) FocusScope.of(context).unfocus();
    } catch (e) {
      print("ERROR KIRIM KOMENTAR: $e"); // Debugging penting!
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Gagal: $e")));
      }
    } finally {
      if (mounted) setState(() => isSending = false);
    }
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return "Baru saja";
    DateTime date = timestamp.toDate();
    return "${date.day}/${date.month} ${date.hour}:${date.minute.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      // Input Komentar
      bottomNavigationBar: Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom + 10,
          top: 10,
          left: 16,
          right: 16,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              offset: const Offset(0, -4),
              blurRadius: 10,
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _commentController,
                enabled: !isSending, // Disable saat loading
                decoration: InputDecoration(
                  hintText: "Tulis komentar...",
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                ),
              ),
            ),
            const SizedBox(width: 10),
            CircleAvatar(
              backgroundColor: isSending ? Colors.grey : Colors.indigo,
              child: IconButton(
                icon: isSending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.send, color: Colors.white, size: 20),
                onPressed: isSending ? null : _sendComment,
              ),
            ),
          ],
        ),
      ),
      body: CustomScrollView(
        slivers: [
          // Header Gambar
          SliverAppBar(
            expandedHeight: 300.0,
            floating: false,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Hero(
                tag: widget.news['image']!,
                child: Image.network(widget.news['image']!, fit: BoxFit.cover),
              ),
            ),
          ),

          // Isi Berita
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Label Kategori
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      widget.news['category'] ?? "Berita Terbaru",
                      style: const TextStyle(
                        color: Colors.indigo,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    widget.news['title']!,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    widget.news['desc'] ?? "Konten tidak tersedia.",
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[800],
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 30),
                  const Text(
                    "Komentar",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),

          // LIST KOMENTAR
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('comments')
                .where('newsTitle', isEqualTo: widget.news['title'])
                // HAPUS .orderBy DULU JIKA ERROR INDEX MASIH MUNCUL
                // .orderBy('timestamp', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                // Tampilkan error di UI agar kelihatan
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Text(
                      "Error memuat komentar: ${snapshot.error}",
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverToBoxAdapter(
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20.0),
                    child: Text(
                      "Belum ada komentar.",
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                );
              }

              // Sorting manual di sisi Client (solusi sementara jika malas buat index)
              var comments = snapshot.data!.docs;
              comments.sort((a, b) {
                var tA =
                    (a['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
                var tB =
                    (b['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now();
                return tB.compareTo(tA); // Descending (Terbaru di atas)
              });

              return SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  var data = comments[index].data() as Map<String, dynamic>;
                  bool isMe = data['userId'] == user?.uid;

                  return Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isMe ? Colors.indigo.shade50 : Colors.white,
                      border: Border.all(color: Colors.grey.shade200),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              data['userName'] ?? 'Anonim',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              _formatTimestamp(data['timestamp']),
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(data['text'] ?? ''),
                      ],
                    ),
                  );
                }, childCount: comments.length),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}
