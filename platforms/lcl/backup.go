// ICOStart 桌面备份工具，仅依赖 Go 标准库。
package main

import (
	"archive/zip"
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

type object = map[string]interface{}
type manifest struct {
	Format  string            `json:"format"`
	Version int               `json:"formatVersion"`
	Created string            `json:"createdAtUtc"`
	Profile string            `json:"profileSha256"`
	Assets  map[string]string `json:"assets"`
}

var assetName = regexp.MustCompile(`^assets/[a-f0-9]{64}\.(png|jpg|jpeg|bmp|ico|exe|dll|icl|lnk)$`)

// 2026-12-06：保留 JSON 原数值精度，拒绝未知配置版本。
func decode(data []byte) (object, error) {
	d := json.NewDecoder(bytes.NewReader(data))
	d.UseNumber()
	var p object
	if err := d.Decode(&p); err != nil {
		return nil, err
	}
	if p == nil || (p["schemaVersion"] != nil && p["schemaVersion"] != json.Number("1")) {
		return nil, errors.New("无效配置版本")
	}
	if d.Decode(new(interface{})) != io.EOF {
		return nil, errors.New("配置尾部数据无效")
	}
	return p, nil
}

// 2026-12-06：逐项访问现有协议中的资源字段，其他字段原样保留。
func resources(p object, visit func(string, string) (string, error)) error {
	fields := []struct {
		row object
		key string
	}{{p, "customBackgroundPath"}}
	for _, key := range []string{"categories", "items"} {
		rows, ok := p[key].([]interface{})
		if !ok {
			return fmt.Errorf("缺少 %s", key)
		}
		for _, r := range rows {
			row, ok := r.(object)
			if !ok {
				return errors.New("栏目或项目格式错误")
			}
			keys := []string{"iconName"}
			if key == "items" {
				keys = []string{"iconPath", "target"}
			}
			for _, k := range keys {
				fields = append(fields, struct {
					row object
					key string
				}{row, k})
			}
		}
	}
	for _, f := range fields {
		if path, ok := f.row[f.key].(string); ok && path != "" {
			replacement, err := visit(f.key, path)
			if err != nil {
				return err
			}
			f.row[f.key] = replacement
		}
	}
	return nil
}

// 2026-12-06：限制流读取量，压缩包和本机资源使用同一上限。
func limited(r io.Reader, max int64) ([]byte, error) {
	data, err := io.ReadAll(io.LimitReader(r, max+1))
	if int64(len(data)) > max {
		return nil, errors.New("文件超过容量限制")
	}
	return data, err
}

// 2026-12-06：读取普通文件并限制内存占用。
func readFile(path string, max int64) ([]byte, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	return limited(f, max)
}

// 2026-12-06：生成 Windows 备份协议规定的小写 SHA-256。
func digest(data []byte) string { return fmt.Sprintf("%x", sha256.Sum256(data)) }

// 2026-12-06：以同目录临时文件写入，完成后替换目标。
func atomic(path string, write func(*os.File) error) error {
	f, err := os.CreateTemp(filepath.Dir(path), ".icostart-*")
	if err != nil {
		return err
	}
	defer os.Remove(f.Name())
	err = write(f)
	closeErr := f.Close()
	if err != nil {
		return err
	}
	if closeErr != nil {
		return closeErr
	}
	return os.Rename(f.Name(), path)
}

// 2026-12-06：写入版本二清单并按内容哈希去重资源。
func export(src, dst, root string) error {
	b, err := readFile(src, 10<<20)
	if err != nil {
		return err
	}
	p, err := decode(b)
	if err != nil {
		return err
	}
	m := manifest{"icostart-backup", 2, time.Now().UTC().Format(time.RFC3339), "", map[string]string{}}
	return atomic(dst, func(f *os.File) error {
		z := zip.NewWriter(f)
		total := 0
		put := func(name string, b []byte) error {
			w, e := z.Create(name)
			if e != nil {
				return e
			}
			_, e = w.Write(b)
			return e
		}
		err := resources(p, func(key, path string) (string, error) {
			ext := strings.ToLower(filepath.Ext(path))
			if key == "target" && !(ext == ".lnk" && strings.HasPrefix(path, filepath.Clean(root)+string(os.PathSeparator))) {
				return path, nil
			}
			if !strings.ContainsAny(path, `/\`) && ext == "" {
				return path, nil
			}
			data, e := readFile(path, 32<<20)
			if e != nil {
				return "", e
			}
			hash := digest(data)
			name := "assets/" + hash + ext
			if !assetName.MatchString(name) {
				return "", errors.New("不支持的资源类型")
			}
			if _, ok := m.Assets[name]; !ok {
				total += len(data)
				if total > 118<<20 || len(m.Assets) >= 510 {
					return "", errors.New("资源超限")
				}
				if e = put(name, data); e != nil {
					return "", e
				}
				m.Assets[name] = hash
			}
			return "@backup/" + name, nil
		})
		if err != nil {
			return err
		}
		data, err := json.Marshal(p)
		if err != nil {
			return err
		}
		m.Profile = digest(data)
		if err = put("profile.json", data); err != nil {
			return err
		}
		meta, err := json.Marshal(m)
		if err != nil {
			return err
		}
		if err = put("manifest.json", meta); err != nil {
			return err
		}
		return z.Close()
	})
}

// 2026-12-06：先验证全部条目和摘要，再将资源写入私有目录并交回配置草稿。
func restore(src, dst, root string) error {
	z, err := zip.OpenReader(src)
	if err != nil {
		return err
	}
	defer z.Close()
	if len(z.File) > 512 {
		return errors.New("条目超限")
	}
	files := map[string][]byte{}
	total := 0
	for _, f := range z.File {
		name := f.Name
		limit := int64(32 << 20)
		if name == "manifest.json" || name == "profile.json" {
			limit = 10 << 20
		} else if !assetName.MatchString(name) {
			return errors.New("不支持的资源名称")
		}
		if _, ok := files[name]; ok || f.UncompressedSize64 > uint64(limit) || f.Flags&1 != 0 {
			return errors.New("条目重复、加密或过大")
		}
		r, e := f.Open()
		if e != nil {
			return e
		}
		data, e := limited(r, limit)
		r.Close()
		if e != nil {
			return e
		}
		total += len(data)
		if total > 128<<20 {
			return errors.New("备份超限")
		}
		files[name] = data
	}
	var m manifest
	if err = json.Unmarshal(files["manifest.json"], &m); err != nil {
		return err
	}
	data := files["profile.json"]
	if m.Format != "icostart-backup" || (m.Version != 1 && m.Version != 2) || !strings.EqualFold(m.Profile, digest(data)) || len(files) != len(m.Assets)+2 || (m.Version == 1 && len(files) != 2) || (m.Version == 2 && m.Assets == nil) {
		return errors.New("备份清单或配置摘要错误")
	}
	for name, hash := range m.Assets {
		raw, ok := files[name]
		if !ok || !assetName.MatchString(name) || !strings.EqualFold(hash, digest(raw)) || name[7:71] != digest(raw) {
			return errors.New("资源校验失败")
		}
	}
	p, err := decode(data)
	if err != nil {
		return err
	}
	dir := ""
	ok := false
	if len(m.Assets) > 0 {
		if err = os.MkdirAll(root, 0700); err != nil {
			return err
		}
		dir, err = os.MkdirTemp(root, "restore-")
		if err != nil {
			return err
		}
		defer func() {
			if !ok {
				os.RemoveAll(dir)
			}
		}()
	}
	err = resources(p, func(key, path string) (string, error) {
		if !strings.HasPrefix(path, "@backup/") {
			return path, nil
		}
		name := strings.TrimPrefix(path, "@backup/")
		if _, exists := m.Assets[name]; !exists {
			return "", errors.New("清单缺少引用的资源")
		}
		return filepath.Join(dir, filepath.Base(name)), nil
	})
	if err != nil {
		return err
	}
	for name := range m.Assets {
		if err = os.WriteFile(filepath.Join(dir, filepath.Base(name)), files[name], 0600); err != nil {
			return err
		}
	}
	encoded, err := json.Marshal(p)
	if err != nil {
		return err
	}
	err = atomic(dst, func(f *os.File) error { _, e := f.Write(encoded); return e })
	ok = err == nil
	return err
}

// 2026-12-06：执行窗体请求的备份命令，通过退出码返回结果。
func main() {
	var err error
	if len(os.Args) != 5 {
		err = errors.New("需要操作、源、目标和资源目录")
	} else {
		switch os.Args[1] {
		case "export":
			err = export(os.Args[2], os.Args[3], os.Args[4])
		case "import":
			err = restore(os.Args[2], os.Args[3], os.Args[4])
		default:
			err = errors.New("未知操作")
		}
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
