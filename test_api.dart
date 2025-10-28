#!/usr/bin/env dart

import 'dart:io';
import 'lib/features/content_library/data/datasources/cloud_media_data_source.dart';

void main() async {
  print('Testing Cloud Media Data Source API Integration...\n');

  final dataSource = CloudMediaDataSource();

  try {
    // Test music files
    print('🎵 Testing Music Files API...');
    final musicFiles = await dataSource.getMusicFiles();
    print('✅ Music API Success: Found ${musicFiles.length} files');
    for (final file in musicFiles) {
      print('  - ${file.title} (${file.url})');
    }
    print('');

    // Test movie files
    print('🎬 Testing Movie Files API...');
    final movieFiles = await dataSource.getMovieFiles();
    print('✅ Movie API Success: Found ${movieFiles.length} files');
    for (final file in movieFiles) {
      print('  - ${file.title} (${file.url})');
    }
    print('');

    // Test getting all media
    print('📁 Testing All Media...');
    final allMedia = await dataSource.getAllMedia();
    print('✅ All Media Success: Found ${allMedia.length} total files');

    print('\n🎉 All API tests passed successfully!');
  } catch (e) {
    print('❌ API Test Failed: $e');
    exit(1);
  } finally {
    dataSource.dispose();
  }
}
