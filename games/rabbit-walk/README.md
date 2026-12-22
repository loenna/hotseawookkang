# Rabbit Walk

이 PC에서는 RabbitWalk.cmd를 더블클릭하면 설치된 Godot 4.7.2로 실행됩니다. 다른 PC에서는 Godot 표준 버전에서 project.godot을 불러와 F5를 누르세요.

- WASD 또는 방향키로 걷기. Shift를 함께 누르면 달리고 놓으면 다시 걷습니다.
- 마우스 오른쪽 버튼을 누르고 드래그해 시점 회전
- 마우스 휠로 확대 및 축소
- R로 위치와 카메라 초기화

## 걷기와 달리기
- Project_B의 BS_Walk_Run에 연결된 Dwarf_Walk를 rabbit.glb의 뼈대에 맞춰 dwarf_walk.res로 변환했습니다. 60fps, 1.1초, 67개 키로 구성되며 발바닥 높이에 맞게 골반 위치를 보정했습니다.
- main.gd는 실제 이동 속도에 따라 정지, 걷기, 달리기를 혼합합니다. 걷기는 초당 1.30m, 달리기는 초당 6.00m입니다. 달리기는 Project_B의 Standard_Run을 변환한 standard_run.res를 사용합니다. W로 나무 상자를 밀 수 있습니다.
- 리깅 수정본은 source/Rabbit_Arms_UE.blend에 있습니다. 미리보기는 build/RabbitRun.mp4입니다.

## 양팔 물리
- arm_chain.gd에서 팔의 물리 회전을 섞습니다. Garden 노드의 Arm Physics Weight 기본값은 0.78입니다. 0이면 기본 동작, 1이면 물리 자세만 보입니다. 값과 관계없이 물리 접촉은 계속 계산합니다.
- 어깨는 쇄골을 따라가며 상완, 아래팔, 손은 각각 독립된 물리 몸체입니다. Jolt 120Hz 기준으로 조정했습니다. 팔끼리와 몸통은 충돌에서 제외했습니다.
- Garden의 Head Inertia와 Ear Inertia로 머리와 귀의 추가 반동을 따로 조절합니다. 기본값은 각각 1.0이고 범위는 0~1.5입니다.

## 급정지 반동
- neck_physics.gd에서 목을 축으로 머리의 회전을 계산합니다. 이동 속도가 줄어들면 머리가 앞으로 쏠리고, 외적으로 계산한 복원 토크에 따라 반동이 점차 줄어듭니다. 머리의 물리 몸체는 회전 계산에만 사용합니다.
- build/RabbitHeadBounce.mp4에서 약 2초와 5초에 걷기와 달리기의 정지 동작을 비교할 수 있습니다.
