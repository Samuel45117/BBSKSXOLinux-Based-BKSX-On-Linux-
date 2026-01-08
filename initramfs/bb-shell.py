#!/usr/bin/env python3
import os
import sys
import urllib.request
import urllib.parse
import subprocess
import traceback
import shutil

class FileSystem:
    def __init__(self):
        # Estrutura: lista de entradas [tipo, nome, path, conteúdo]
        # tipo: 0=vazio, 1=arquivo, 2=pasta
        self.entries = []
        for _ in range(20):
            self.entries.append({
                'type': 0,
                'name': '',
                'path': '',
                'content': b''
            })
        self.current_dir = '/'

    def find_by_fullpath(self, fullpath):
        """Buscar item a partir de um caminho absoluto ou relativo.
        Retorna a entrada correspondente ou None.
        """
        if not fullpath:
            return None
        # Normalizar caminho
        path = fullpath
        if not path.startswith('/'):
            # relativo ao current_dir
            base = self.current_dir.rstrip('/')
            if base == '':
                path = '/' + path
            else:
                path = base + '/' + path
        # remover '//'
        while '//' in path:
            path = path.replace('//', '/')
        name = os.path.basename(path)
        dirpath = os.path.dirname(path)
        if dirpath == '':
            dirpath = '/'
        # garantir que dirpath não termine com '/' a menos que seja raiz
        if dirpath != '/' and dirpath.endswith('/'):
            dirpath = dirpath.rstrip('/')
        for e in self.entries:
            if e['type'] == 0:
                continue
            if e['name'].lower() == name.lower() and e['path'] == dirpath:
                return e
        return None    
    def find_slot(self):
        for i, entry in enumerate(self.entries):
            if entry['type'] == 0:
                return i
        return -1
    
    def find_item(self, name, item_type=None):
        for entry in self.entries:
            if entry['type'] == 0:
                continue
            if entry['path'] != self.current_dir:
                continue
            if entry['name'].lower() == name.lower():
                if item_type is None or entry['type'] == item_type:
                    return entry
        return None
    
    def list_items(self):
        items = []
        for entry in self.entries:
            if entry['type'] == 0:
                continue
            if entry['path'] == self.current_dir:
                items.append(entry)
        return items
    
    def delete_item(self, name):
        for entry in self.entries:
            if entry['type'] == 0:
                continue
            if entry['path'] != self.current_dir:
                continue
            if entry['name'].lower() == name.lower():
                entry['type'] = 0
                entry['name'] = ''
                entry['path'] = ''
                entry['content'] = ''
                return True
        return False

class BKSXShell:
    def __init__(self):
        self.fs = FileSystem()
        self.running = True
    
    def clear_screen(self):
        os.system('cls' if os.name == 'nt' else 'clear')
    
    def print_prompt(self):
        prompt = f"BKSX$:{self.fs.current_dir}> "
        print(prompt, end='', flush=True)
    
    def read_command(self):
        try:
            return input().strip()
        except EOFError:
            return 'exit'
        except KeyboardInterrupt:
            print()
            return ''
    
    def compare_cmd(self, cmd, target):
        return cmd.lower() == target.lower()
    
    def process_command(self, cmd_line):
        if not cmd_line:
            return
        
        parts = cmd_line.split(maxsplit=1)
        cmd = parts[0]
        args = parts[1] if len(parts) > 1 else ''
        
        if self.compare_cmd(cmd, 'help'):
            self.cmd_help()
        elif self.compare_cmd(cmd, 'clear'):
            self.cmd_clear()
        elif self.compare_cmd(cmd, 'echo'):
            self.cmd_echo(args)
        elif self.compare_cmd(cmd, 'bae'):
            self.cmd_bae(args)
        elif self.compare_cmd(cmd, 'mkdir'):
            self.cmd_mkdir(args)
        elif self.compare_cmd(cmd, 'cd'):
            self.cmd_cd(args)
        elif self.compare_cmd(cmd, 'rp'):
            self.cmd_rp()
        elif self.compare_cmd(cmd, 'ls'):
            self.cmd_ls()
        elif self.compare_cmd(cmd, 'show'):
            self.cmd_show(args)
        elif self.compare_cmd(cmd, 'bhd'):
            self.cmd_bhd(args)
        elif self.compare_cmd(cmd, 'run'):
            self.cmd_run(args)
        elif self.compare_cmd(cmd, 'reboot'):
            self.cmd_reboot()
        elif self.compare_cmd(cmd, 'rm'):
            self.cmd_rm(args)
        elif self.compare_cmd(cmd, 'exit'):
            self.running = False
        else:
            print("Comando invalido")
    
    def cmd_help(self):
        print("Comandos:")
        print(" help clear echo ls")
        print(" bae - Editor")
        print(" bhd - Baixa URL para pasta")
        print(" run - Executa .bef (ELF)")
        print(" show - Ver conteudo")
        print(" mkdir - Criar pasta")
        print(" cd - Entrar pasta")
        print(" rm - Remover arquivo/pasta")
        print(" rp - Voltar raiz")
        print(" reboot - Reiniciar")
        print(" exit - Sair")
    
    def cmd_clear(self):
        self.clear_screen()
    
    def cmd_echo(self, args):
        print(args)
    
    def cmd_bae(self, args):
        if not args:
            print("Especifique um nome")
            return
        
        filename = args.split()[0]
        if len(filename) > 31:
            filename = filename[:31]
        
        print("\nEditor BAE - Digite o conteudo (linha vazia para finalizar)")
        print("-----------------------------------------------------------")
        
        lines = []
        while True:
            try:
                line = input()
                if line == '':
                    break
                lines.append(line)
            except (EOFError, KeyboardInterrupt):
                print()
                break
        
        content = '\n'.join(lines).encode('utf-8')
        
        if content:
            slot = self.fs.find_slot()
            if slot == -1:
                print("Sistema de arquivos cheio")
                return
            
            # Verificar se já existe
            existing = self.fs.find_item(filename, 1)
            if existing:
                existing['content'] = content
                print("Arquivo salvo!")
            else:
                self.fs.entries[slot] = {
                    'type': 1,
                    'name': filename,
                    'path': self.fs.current_dir,
                    'content': content
                }
                print("Arquivo salvo!")
    
    def cmd_mkdir(self, args):
        if not args:
            print("Especifique um nome")
            return
        
        dirname = args.split()[0]
        if len(dirname) > 31:
            dirname = dirname[:31]
        
        # Verificar se já existe
        if self.fs.find_item(dirname):
            print("Ja existe com esse nome")
            return
        
        slot = self.fs.find_slot()
        if slot == -1:
            print("Sistema de arquivos cheio")
            return
        
        self.fs.entries[slot] = {
            'type': 2,
            'name': dirname,
            'path': self.fs.current_dir,
            'content': ''
        }
        print("Pasta criada")
    
    def cmd_cd(self, args):
        if not args:
            print(self.fs.current_dir)
            return
        
        dirname = args.split()[0]
        
        # Procurar diretório
        dir_entry = self.fs.find_item(dirname, 2)
        if not dir_entry:
            print("Pasta nao encontrada")
            return
        
        # Construir novo path
        if self.fs.current_dir == '/':
            new_path = f"/{dirname}"
        else:
            new_path = f"{self.fs.current_dir}/{dirname}"
        
        if len(new_path) > 32:
            print("Path muito longo")
            return
        
        self.fs.current_dir = new_path
    
    def cmd_rp(self):
        self.fs.current_dir = '/'
        print("Voltou para raiz")
    
    def cmd_ls(self):
        items = self.fs.list_items()
        
        if not items:
            print("(vazio)")
            return
        
        for item in items:
            type_str = " [arquivo]" if item['type'] == 1 else " [pasta]"
            print(f"{item['name']}{type_str}")
    
    def cmd_show(self, args):
        if not args:
            print("Especifique um nome")
            return
        
        filename = args.split()[0]
        
        file_entry = self.fs.find_item(filename, 1)
        if not file_entry:
            print("Arquivo nao encontrado")
            return
        
        content = file_entry['content']
        if not content:
            print("(arquivo vazio)")
            return
        if isinstance(content, (bytes, bytearray)):
            try:
                print(content.decode('utf-8', errors='replace'))
            except Exception:
                print(content.decode('latin-1', errors='replace'))
        else:
            print(content)
    
    def cmd_reboot(self):
        print("Reiniciando...")
        self.fs = FileSystem()
        self.clear_screen()

    def cmd_run(self, args):
        """run <arquivo> [args] -- executa um arquivo (idealmente um ELF .bef)
        grava o conteúdo binário em um arquivo temporário e o executa.
        Aceita caminhos relativos/absolutos como `dir/arquivo.bef` ou `/dir/arquivo.bef`.
        """
        if not args:
            print("Uso: run <arquivo.bef> [args]")
            return
        parts = args.split()
        filename = parts[0]
        extra = parts[1:]

        # Suporta caminho (relativo/absoluto) usando find_by_fullpath
        file_entry = None
        if '/' in filename:
            file_entry = self.fs.find_by_fullpath(filename)
        else:
            file_entry = self.fs.find_item(filename, 1)

        if not file_entry:
            print("Arquivo nao encontrado")
            return

        content = file_entry['content']
        if not content:
            print("Arquivo vazio")
            return

        import tempfile
        try:
            fd, path = tempfile.mkstemp(prefix='bksx_exec_', suffix='_'+os.path.basename(filename))
            # escrever bytes (se for str, codificar)
            data_to_write = content if isinstance(content, (bytes, bytearray)) else str(content).encode('utf-8')
            os.write(fd, data_to_write)
            os.close(fd)
            os.chmod(path, 0o755)

            # Diagnóstico: tentar rodar ldd para listar dependências (se disponível)
            try:
                p = subprocess.run(['ldd', path], capture_output=True, text=True, check=False)
                print("--- ldd output ---")
                if p.stdout:
                    print(p.stdout)
                if p.stderr:
                    print(p.stderr)
            except FileNotFoundError:
                print("Aviso: 'ldd' nao disponível para diagnóstico")
            except Exception:
                print("Erro ao executar ldd para diagnostico")

            print(f"Executando {filename} ...")
            ret = subprocess.call([path] + extra)
            print(f"Processo finalizado com código {ret}")
        except Exception as e:
            print(f"Erro ao executar: {e}")
        finally:
            try:
                os.remove(path)
            except Exception:
                pass

    def cmd_bhd(self, args):
        """bhd <pasta> <url> -- baixa o conteúdo da URL para a pasta especificada
        salva o recurso como o último segmento do path da URL (ou index.html se vazio).
        """
        if not args:
            print("Uso: bhd <nome_da_pasta> <url>")
            return
        parts = args.split(maxsplit=1)
        if len(parts) < 2:
            print("Uso: bhd <nome_da_pasta> <url>")
            return
        folder_name, url = parts[0][:31], parts[1].strip()

        # garantir diretório
        dir_entry = None
        for e in self.fs.entries:
            if e['type'] == 2 and e['name'].lower() == folder_name.lower() and e['path'] == self.fs.current_dir:
                dir_entry = e
                break
        if not dir_entry:
            # criar automaticamente
            self.cmd_mkdir(folder_name)
            for e in self.fs.entries:
                if e['type'] == 2 and e['name'].lower() == folder_name.lower() and e['path'] == self.fs.current_dir:
                    dir_entry = e
                    break
        if not dir_entry:
            print("Falha ao criar/achar pasta")
            return

        # download
        try:
            resp = urllib.request.urlopen(url, timeout=15)
            data = resp.read()
            # armazenar bytes brutos para possibilitar executáveis (ELF) e binários
            content = data
        except Exception as e:
            print(f"Erro ao baixar {url}: {e}")
            return

        # escolher nome do arquivo a partir da URL
        parsed = urllib.parse.urlparse(url)
        path = parsed.path or ''
        fname = os.path.basename(path) or 'index.html'
        if len(fname) > 31:
            fname = fname[:31]

        # verificar slot
        slot = self.fs.find_slot()
        if slot == -1:
            print("Sistema de arquivos cheio")
            return

        # se já existe arquivo com esse nome no diretório, sobrescrever
        existing = None
        for e in self.fs.entries:
            if e['type'] == 1 and e['name'].lower() == fname.lower() and e['path'] == (self.fs.current_dir.rstrip('/') + '/' + folder_name if self.fs.current_dir != '/' else '/' + folder_name):
                existing = e
                break
        target_path = (self.fs.current_dir.rstrip('/') + '/' + folder_name) if self.fs.current_dir != '/' else ('/' + folder_name)
        if existing:
            existing['content'] = content
            print(f"Arquivo '{fname}' atualizado em {folder_name}")
        else:
            self.fs.entries[slot] = {
                'type': 1,
                'name': fname,
                'path': target_path,
                'content': content
            }
            print(f"Arquivo '{fname}' salvo em {folder_name}")
    
    def cmd_rm(self, args):
        if not args:
            print("Especifique um nome")
            return
        
        name = args.split()[0]
        
        if self.fs.delete_item(name):
            print("Removido com sucesso")
        else:
            print("Arquivo nao encontrado")
    
    def run(self):
        self.clear_screen()
        print("BKSX Linux Shell v8.0 - Digite 'help' para ajuda\n")
        
        while self.running:
            self.print_prompt()
            cmd = self.read_command()
            self.process_command(cmd)

if __name__ == '__main__':
    shell = BKSXShell()
    shell.run()
