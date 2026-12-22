# SPDX-License-Identifier: GPL-2.0-or-later
# Settings shared by every C++ part; include before project().
file(STRINGS ${CMAKE_CURRENT_LIST_DIR}/../VERSION SCHIEFER_VERSION LIMIT_COUNT 1)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
# schiefercolors.h must round like Motif; FMA contraction and -ffast-math shift the luminosity
# (common/test_colors.py builds its C++ check with the same flags)
set(SCHIEFER_FP_FLAGS -ffp-contract=off -fno-associative-math)
add_compile_options(${SCHIEFER_FP_FLAGS})
include_directories(${CMAKE_CURRENT_LIST_DIR})
