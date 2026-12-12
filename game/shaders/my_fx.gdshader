shader_type canvas_item;
// 내 VFX 공통 거름(재설계 M5 반복 2 V, docs/redesign/04 §1 위계 "무당 > 위협 > … > 내 공격"). 구동: vfx/fx_budget.gd (한 재질을 여러 노드가 같이 쓴다).
//  ① 무당 둘레(약 1.6u)에 가까울수록 옅게 — 한창 싸울 때도 무당 실루엣이 조각·획에 묻히지 않는다.
//  ② 살아 있는 위협(예고·장판) 위에서는 옅게 — 위협은 반투명이라 밑에 깔린 내 획이 비쳐 자홍이 흐려졌다.
// 색은 건드리지 않고 알파만 곱한다. 좌표 = 월드 px(노드 변환 뒤, 카메라 앞). 가산판 = my_fx_add.gdshader(같은 내용, 섞기만 다름).
#include "res://shaders/my_fx.gdshaderinc"
