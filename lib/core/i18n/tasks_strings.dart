/// Pure Dart multi-language string catalog (`EN`, `PT`, `TH`) for Tasks.
library;

/// Localized user-facing copy across public pages and workspace chrome.
class TasksStrings {
  const TasksStrings._(this.languageCode);

  final String languageCode;

  static const Set<String> supportedCodes = <String>{'en', 'pt', 'th'};

  factory TasksStrings.forCode(String rawCode) {
    final String primary =
        rawCode.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    return TasksStrings._(
      supportedCodes.contains(primary) ? primary : 'en',
    );
  }

  T _pick<T>({required T en, required T pt, required T th}) {
    switch (languageCode) {
      case 'pt':
        return pt;
      case 'th':
        return th;
      default:
        return en;
    }
  }

  // Public Hero and Landing
  String get heroHeadlineSemantic => _pick(
        en: 'Turn intent into motion.',
        pt: 'Transforme intencao em movimento.',
        th: 'เปลี่ยนความตั้งใจให้เป็นการลงมือทำ',
      );

  String get heroHeadlineDisplay => _pick(
        en: 'Turn intent\ninto motion.',
        pt: 'Transforme intencao\nem movimento.',
        th: 'เปลี่ยนความตั้งใจ\nให้เป็นความคืบหน้า',
      );

  String get heroSubtitle => _pick(
        en: 'Start with a calm daily to-do list, then grow into schedules, '
            'roles, and project boards when work scales.',
        pt: 'Comece com uma lista diaria simples e evolua para agendas, '
            'papeis e quadros de projeto quando o trabalho crescer.',
        th: 'เริ่มต้นด้วยรายการงานประจำวันที่เรียบง่าย '
            'แล้วขยายสู่ตารางเวลา บทบาท และบอร์ดโปรเจกต์ได้ทันที',
      );

  List<String> get heroKineticStages => _pick(
        en: const <String>['Capture', 'Schedule', 'Complete'],
        pt: const <String>['Capturar', 'Agendar', 'Concluir'],
        th: const <String>['จดบันทึก', 'จัดตาราง', 'เสร็จสิ้น'],
      );

  String get openWorkspaceCta => _pick(
        en: 'Open Workspace',
        pt: 'Abrir Workspace',
        th: 'เปิดพื้นที่ทำงาน',
      );

  String get signInCta => _pick(
        en: 'Sign In',
        pt: 'Entrar',
        th: 'เข้าสู่ระบบ',
      );

  String get installAnywhereTitle => _pick(
        en: 'Install anywhere',
        pt: 'Instale em qualquer lugar',
        th: 'ติดตั้งได้ทุกอุปกรณ์',
      );

  String get installAnywhereLead => _pick(
        en: 'Native builds for desktop and mobile with hardware-backed storage.',
        pt: 'Aplicativos nativos para desktop e celular com armazenamento protegido.',
        th: 'แอปเนทีฟสำหรับเดสก์ท็อปและมือถือพร้อมการจัดเก็บข้อมูลอย่างปลอดภัย',
      );

  String get twoWaysToWorkTitle => _pick(
        en: 'Two ways to work',
        pt: 'Duas formas de trabalhar',
        th: 'สองรูปแบบการทำงาน',
      );

  String get modeTodoTitle => _pick(
        en: 'Daily To-Do',
        pt: 'Lista Diaria',
        th: 'รายการประจำวัน',
      );

  String get modeTodoBody => _pick(
        en: 'Capture tasks in seconds with Today, Week, and smart horizon views.',
        pt: 'Capture tarefas em segundos com visoes de Hoje, Semana e horizontes.',
        th: 'บันทึกงานในไม่กี่วินาทีด้วยมุมมองวันนี้ รายสัปดาห์ และช่วงเวลาสำคัญ',
      );

  String get modeProjectsTitle => _pick(
        en: 'Structured Projects',
        pt: 'Projetos Estruturados',
        th: 'โปรเจกต์ที่เป็นระบบ',
      );

  String get modeProjectsBody => _pick(
        en: 'Promote any task into Projects, Kanban boards, subtasks, and team workspaces.',
        pt: 'Promova qualquer tarefa para Projetos, quadros Kanban, subtarefas e equipes.',
        th: 'อัปเกรดงานใดๆ เป็นโปรเจกต์ บอร์ด Kanban งานย่อย และพื้นที่ทีมได้ทันที',
      );

  String get builtForRoutinesTitle => _pick(
        en: 'Built for real routines',
        pt: 'Feito para rotinas reais',
        th: 'ออกแบบเพื่อกิจวัตรจริง',
      );

  String get exploreOverviewLink => _pick(
        en: 'Explore overview',
        pt: 'Ver visao geral',
        th: 'ดูภาพรวมทั้งหมด',
      );

  String get featureSchedulesTitle => _pick(
        en: 'Flexible Schedules',
        pt: 'Agendas Flexiveis',
        th: 'ตารางทำซ้ำที่ยืดหยุ่น',
      );

  String get featureSchedulesBody => _pick(
        en: 'Repeat on fixed intervals, custom day loops, or irregular dates.',
        pt: 'Repita em intervalos fixos, ciclos personalizados ou datas especificas.',
        th: 'ตั้งค่าทำซ้ำตามระยะคงที่ รอบวันแบบกำหนดเอง หรือวันที่เฉพาะเจาะจง',
      );

  String get featureRolesTitle => _pick(
        en: 'Life Roles and Goals',
        pt: 'Papeis e Metas',
        th: 'บทบาทและเป้าหมาย',
      );

  String get featureRolesBody => _pick(
        en: 'Separate Worker, Personal, and Sportsman focus from workspace permissions.',
        pt: 'Separe foco profissional, pessoal e esportivo das permissoes do workspace.',
        th: 'แยกบทบาทส่วนตัวออกจากสิทธิ์การเข้าถึงของพื้นที่ทำงานได้อย่างชัดเจน',
      );

  String get featureAiShareTitle => _pick(
        en: 'AI Drafts and Public Share',
        pt: 'Rascunhos de IA e Link Publico',
        th: 'ร่างงาน AI และการแชร์ลิงก์',
      );

  String get featureAiShareBody => _pick(
        en: 'Review drafts from Annotations and share minimal read-only task links.',
        pt: 'Revise rascunhos vindos do Annotations e compartilhe links somente leitura.',
        th: 'ตรวจสอบร่างงานจาก Annotations และแชร์ลิงก์อ่านอย่างเดียวอย่างปลอดภัย',
      );

  // Overview and Downloads
  String get overviewTitle => _pick(
        en: 'From Daily To-Do to Full Workspace',
        pt: 'Da Lista Diaria ao Workspace Completo',
        th: 'จากรายการประจำวันสู่พื้นที่ทำงานเต็มรูปแบบ',
      );

  String get overviewLead => _pick(
        en: 'Keep everyday lists calm while unlocking structured engineering workflows on demand.',
        pt: 'Mantenha o uso diario simples e ative fluxos estruturados quando precisar.',
        th: 'จัดการงานประจำวันได้อย่างสบายใจ พร้อมปลดล็อกเวิร์กโฟลว์เชิงลึกเมื่อต้องการ',
      );

  String get workflowTitle => _pick(
        en: 'What, When, Who, and Why Stay Independent',
        pt: 'O Que, Quando, Quem e Por Que Independentes',
        th: 'แยกส่วนงาน เวลา บทบาท และเป้าหมายอย่างอิสระ',
      );

  String get downloadsTitle => _pick(
        en: 'Download Tasks for Every Device',
        pt: 'Baixe o Tasks para Todos os Dispositivos',
        th: 'ดาวน์โหลด Tasks สำหรับทุกอุปกรณ์',
      );

  String get downloadsSubtitle => _pick(
        en: 'Install native builds for Linux (x86_64), macOS, iOS and iPadOS, and Android. '
            'All downloads and checksums resolve through api.asodya.com.',
        pt: 'Instale compilacoes nativas para Linux (x86_64), macOS, iOS e iPadOS e Android. '
            'Todos os pacotes e verificacoes sao servidos por api.asodya.com.',
        th: 'ติดตั้งแอปเนทีฟสำหรับ Linux (x86_64), macOS, iOS, iPadOS และ Android '
            'โดยไฟล์ติดตั้งและค่าตรวจสอบความถูกต้องทั้งหมดส่งผ่าน api.asodya.com',
      );

  String get downloadsUpdatesTitle => _pick(
        en: 'Updates and Verification',
        pt: 'Atualizacoes e Verificacao',
        th: 'การอัปเดตและการตรวจสอบ',
      );

  String get downloadsUpdatesBody => _pick(
        en: 'Re-run the Linux installer or download the latest release archive here whenever a new version ships. '
            'Your workspaces and tasks stay synced automatically across devices.',
        pt: 'Execute novamente o instalador do Linux ou baixe o pacote mais recente aqui a cada lancamento. '
            'Seus workspaces e tarefas permanecem sincronizados entre dispositivos.',
        th: 'รันตัวติดตั้ง Linux ซ้ำหรือดาวน์โหลดเวอร์ชันล่าสุดได้ที่นี่เมื่อมีการอัปเดตใหม่ '
            'พื้นที่ทำงานและงานของคุณจะซิงค์ข้ามอุปกรณ์ให้อัตโนมัติ',
      );

  String get buildFromSourceTitle => _pick(
        en: 'Build from Source',
        pt: 'Compilar do Codigo-Fonte',
        th: 'สร้างแอปจากซอร์สโค้ด',
      );

  String get buildFromSourceBody => _pick(
        en: 'Tasks source code is public. Clone the repository and build locally with Flutter.',
        pt: 'O codigo-fonte do Tasks e publico. Clone o repositorio e compile localmente com Flutter.',
        th: 'ซอร์สโค้ดของ Tasks เปิดเผยต่อสาธารณะ สามารถโคลนและคอมไพล์ด้วย Flutter ได้ทันที',
      );

  String get refreshLabel => _pick(
        en: 'Refresh',
        pt: 'Atualizar',
        th: 'รีเฟรช',
      );

  String get allPlatformsLabel => _pick(
        en: 'All Platforms',
        pt: 'Todas as Plataformas',
        th: 'ทุกแพลตฟอร์ม',
      );

  String get aboutRedirectTitle => _pick(
        en: 'About Asodya',
        pt: 'Sobre a Asodya',
        th: 'เกี่ยวกับ Asodya',
      );

  String get aboutRedirectBody => _pick(
        en: 'Company story and background live centrally on asodya.com/about.',
        pt: 'A historia e os detalhes da plataforma ficam em asodya.com/about.',
        th: 'ข้อมูลองค์กรและความเป็นมาของ Asodya อยู่ที่ asodya.com/about',
      );

  String get contactRedirectTitle => _pick(
        en: 'Contact Support',
        pt: 'Contatar Suporte',
        th: 'ติดต่อฝ่ายสนับสนุน',
      );

  String get contactRedirectBody => _pick(
        en: 'Support requests for Tasks route directly to supports.asodya.com.',
        pt: 'Solicitacoes de suporte do Tasks vao diretamente para supports.asodya.com.',
        th: 'การแจ้งปัญหาสำหรับ Tasks ส่งตรงไปยัง supports.asodya.com',
      );

  String get signInWorkspaceTitle => _pick(
        en: 'Sign in to open your workspace',
        pt: 'Entre para abrir seu workspace',
        th: 'เข้าสู่ระบบเพื่อเปิดพื้นที่ทำงาน',
      );

  String get signInWorkspaceBody => _pick(
        en: 'Sign in with your Asodya account to access your workspaces, tasks, goals, and AI drafts.',
        pt: 'Entre com sua conta Asodya para acessar workspaces, tarefas, metas e rascunhos de IA.',
        th: 'เข้าสู่ระบบด้วยบัญชี Asodya เพื่อเข้าถึงพื้นที่ทำงาน งาน เป้าหมาย และร่างงาน AI',
      );

  String get backHomeLabel => _pick(
        en: 'Back to Home',
        pt: 'Voltar ao Inicio',
        th: 'กลับหน้าหลัก',
      );

  // Workspace Sidebar & Header Copy
  String get sectionPlanning => _pick(
        en: 'Planning',
        pt: 'Planejamento',
        th: 'การวางแผน',
      );

  String get sectionWorkspaces => _pick(
        en: 'Workspaces & Projects',
        pt: 'Workspaces e Projetos',
        th: 'พื้นที่ทำงานและโปรเจกต์',
      );

  String get sectionRolesGoals => _pick(
        en: 'Roles & Goals',
        pt: 'Papeis e Metas',
        th: 'บทบาทและเป้าหมาย',
      );

  String get navToday => _pick(
        en: 'Today',
        pt: 'Hoje',
        th: 'วันนี้',
      );

  String get navWeek => _pick(
        en: 'Week',
        pt: 'Semana',
        th: 'สัปดาห์นี้',
      );

  String get navMonthHorizons => _pick(
        en: 'Month & Horizons',
        pt: 'Mes e Horizontes',
        th: 'รายเดือนและช่วงเวลา',
      );

  String get navDrafts => _pick(
        en: 'Inbox / Drafts',
        pt: 'Entrada / Rascunhos',
        th: 'กล่องร่างงาน',
      );

  String get navBoard => _pick(
        en: 'Board & Lists',
        pt: 'Quadro e Listas',
        th: 'บอร์ดและรายการ',
      );

  String get navGoals => _pick(
        en: 'Goals & Roles',
        pt: 'Metas e Papeis',
        th: 'เป้าหมายและบทบาท',
      );

  String get headerToday => _pick(
        en: 'Today and Horizons',
        pt: 'Hoje e Horizontes',
        th: 'งานวันนี้และช่วงเวลา',
      );

  String get headerWeek => _pick(
        en: 'This Week',
        pt: 'Esta Semana',
        th: 'สัปดาห์นี้',
      );

  String get headerHorizons => _pick(
        en: 'Month and Horizons',
        pt: 'Mes e Horizontes',
        th: 'เดือนนี้และช่วงเวลา',
      );

  String get headerBoard => _pick(
        en: 'Projects and Board',
        pt: 'Projetos e Quadro',
        th: 'โปรเจกต์และบอร์ด',
      );

  String get headerGoals => _pick(
        en: 'Roles and Goals',
        pt: 'Papeis e Metas',
        th: 'บทบาทและเป้าหมาย',
      );

  String get headerDrafts => _pick(
        en: 'AI Drafts Inbox',
        pt: 'Caixa de Rascunhos de IA',
        th: 'กล่องร่างงานจาก AI',
      );

  String get newTaskLabel => _pick(
        en: 'New Task',
        pt: 'Nova Tarefa',
        th: 'งานใหม่',
      );

  String get workspaceLabel => _pick(
        en: 'Workspace',
        pt: 'Workspace',
        th: 'พื้นที่ทำงาน',
      );

  String get personalLabel => _pick(
        en: 'Personal',
        pt: 'Pessoal',
        th: 'ส่วนตัว',
      );

  String get searchDesktopHint => _pick(
        en: 'Search tasks, goals, or drafts...',
        pt: 'Buscar tarefas, metas ou rascunhos...',
        th: 'ค้นหางาน เป้าหมาย หรือร่างงาน...',
      );

  String get searchMobileHint => _pick(
        en: 'Search tasks...',
        pt: 'Buscar tarefas...',
        th: 'ค้นหางาน...',
      );

  String get syncAttentionLabel => _pick(
        en: 'Sync attention needed',
        pt: 'Atencao na sincronizacao',
        th: 'ต้องตรวจสอบการซิงค์',
      );

  String get syncingTasksLabel => _pick(
        en: 'Syncing tasks...',
        pt: 'Sincronizando tarefas...',
        th: 'กำลังซิงค์งาน...',
      );

  String syncedTasksCount(int count) => _pick(
        en: '$count task(s) synced',
        pt: '$count tarefa(s) sincronizada(s)',
        th: 'ซิงค์แล้ว $count รายการ',
      );
}
