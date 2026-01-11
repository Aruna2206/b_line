import 'package:flutter/material.dart';

enum ErrorType { noData, noSearchFound, backendError, noNetwork }

class AppErrorWidget extends StatelessWidget {
  final ErrorType type;
  final VoidCallback? onRetry;

  const AppErrorWidget({super.key, required this.type, this.onRetry});

  @override
  Widget build(BuildContext context) {
    // Configuration based on error type
    String title;
    String message;
    String imagePath;

    switch (type) {
      case ErrorType.noData:
        title = "No Data Available";
        message = "It looks like there's nothing to show here right now.";
        imagePath = "assets/images/no_data.png"; // Change to your asset path
        break;
      case ErrorType.noSearchFound:
        title = "No Results Found";
        message = "We couldn't find what you're looking for. Try a different keyword.";
        imagePath = "assets/images/no_search.png"; 
        break;
      case ErrorType.backendError:
        title = "System Hiccup";
        message = "Our servers are acting up. We are working to fix this!";
        imagePath = "assets/images/server_error.png";
        break;
      case ErrorType.noNetwork:
        title = "Connection Lost";
        message = "Please check your internet connection and try again.";
        imagePath = "assets/images/no_internet.png";
        break;
    }

    // Responsive design: getting screen width to scale images
    double screenWidth = MediaQuery.of(context).size.width;

    return Center(
      child: SingleChildScrollView( // Added for small screen responsiveness
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 1. Attractive Asset Image
            Image.asset(
              imagePath,
              width: screenWidth * 0.6, // Professional scaling
              // fit: Box Cary.contain,
              // Error handling if image is missing
              errorBuilder: (context, error, stackTrace) => Icon(
                Icons.image_not_supported_outlined,
                size: 100,
                color: Colors.grey.withOpacity(0.5),
              ),
            ),
            
            const SizedBox(height: 32),

            // 2. Title Text
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            
            const SizedBox(height: 12),

            // 3. User-friendly Message
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                height: 1.5,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            
            const SizedBox(height: 40),

            // 4. Professional Action Button
            if (onRetry != null)
              SizedBox(
                width: 200,
                height: 50,
                child: ElevatedButton(
                  onPressed: onRetry,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    "Try Again",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}