cmake_minimum_required(VERSION 3.22.1)
project(parallax LANGUAGES CXX)

add_library(
    parallax
    SHARED
    parallax_layer.cpp
)

target_compile_options(
    parallax
    PRIVATE
    -std=c++20
    -O3
    -fvisibility=hidden
)
