import java.nio.file.*;
import java.security.*;
class MaakSleutel {
 public static void main(String[] args) throws Exception {
  Path path=Paths.get(args[0]);
  if(Files.exists(path))return;
  Files.createDirectories(path.getParent());
  KeyPairGenerator gen=KeyPairGenerator.getInstance("RSA");
  gen.initialize(4096);
  Files.write(path,gen.generateKeyPair().getPrivate().getEncoded(),StandardOpenOption.CREATE_NEW);
 }
}
