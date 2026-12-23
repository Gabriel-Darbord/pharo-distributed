"
I ask HDFS for files through WebHDFS, its interface over HTTP. A path is a text that begins with a slash.

	client := DsHdfsClient url: 'http://localhost:9870' user: 'hadoop'.
	client list: '/'.
	client read: '/data/words.txt' from: 0 size: 100

The name node knows the files. It answers the address of a data node for what is in them, so this image must reach the data nodes by the names that HDFS gives them.

I keep nothing open between two requests, so that I can be sent to a worker. The user is a name that HDFS believes: I do not know Kerberos.
"
Class {
	#name : 'DsHdfsClient',
	#superclass : 'Object',
	#instVars : [
		'url',
		'user'
	],
	#category : 'Distributed-Hadoop-Files',
	#package : 'Distributed-Hadoop',
	#tag : 'Files'
}

{ #category : 'instance creation' }
DsHdfsClient class >> url: aString user: aNameOrNil [

	^ self new
		  setUrl: aString user: aNameOrNil;
		  yourself
]

{ #category : 'comparing' }
DsHdfsClient >> = anObject [

	^ self species = anObject species and: [ url = anObject url and: [ user = anObject user ] ]
]

{ #category : 'private' }
DsHdfsClient >> answerFrom: aStream [
	"A data node says that it is ready for the bytes, although nobody asked, and then gives its answer."

	| response |
	[
		response := ZnResponse readFrom: aStream.
		response code = 100 ] whileTrue.
	^ response
]

{ #category : 'private' }
DsHdfsClient >> check: anHttpClient [
	"Signal what HDFS says when it does not do what was asked."

	anHttpClient isSuccess ifTrue: [ ^ self ].
	DsHdfsError signalFrom: anHttpClient
]

{ #category : 'operations' }
DsHdfsClient >> createDirectory: aPath [

	^ self
		  send: #PUT
		  operation: 'MKDIRS'
		  on: aPath
		  parameters: #(  )
]

{ #category : 'operations' }
DsHdfsClient >> delete: aPath [
	"A directory must be empty."

	self
		truthOf: (self
				 send: #DELETE
				 operation: 'DELETE'
				 on: aPath
				 parameters: { ('recursive' -> 'false') })
		else: 'Cannot delete ' , aPath
]

{ #category : 'private' }
DsHdfsClient >> encoded: aLocation [
	"HDFS leaves the characters that are not ASCII as they are in an address, and Zinc refuses them."

	^ String streamContents: [ :stream |
			  aLocation do: [ :each |
					  each asInteger < 128
						  ifTrue: [ stream nextPut: each ]
						  ifFalse: [
								  each asString utf8Encoded do: [ :byte |
										  stream
											  nextPut: $%;
											  nextPutAll: (byte printPaddedWith: $0 to: 2 base: 16) ] ] ] ]
]

{ #category : 'private' }
DsHdfsClient >> execute: aBlock [

	| http |
	http := ZnClient new.
	^ [
		  aBlock value: (http
				   timeout: self timeout;
				   yourself) ] ensure: [ http close ]
]

{ #category : 'comparing' }
DsHdfsClient >> hash [

	^ url hash bitXor: user hash
]

{ #category : 'operations' }
DsHdfsClient >> list: aPath [
	"Answer a dictionary for each file and directory in this one, or for the file itself."

	^ ((self
		    send: #GET
		    operation: 'LISTSTATUS'
		    on: aPath
		    parameters: #(  )) at: 'FileStatuses') at: 'FileStatus'
]

{ #category : 'private' }
DsHdfsClient >> locationFor: anOperation of: aPath parameters: anArray [
	"The name node answers the address of the data node that has the bytes, or that takes them."

	| method |
	method := anOperation = 'CREATE'
		          ifTrue: [ #PUT ]
		          ifFalse: [ #GET ].
	^ self encoded: ((self
			    send: method
			    operation: anOperation
			    on: aPath
			    parameters: anArray , { ('noredirect' -> 'true') }) at: 'Location')
]

{ #category : 'operations' }
DsHdfsClient >> read: aPath from: position size: size [
	"Answer the bytes, fewer when the file ends before."

	| location |
	location := self locationFor: 'OPEN' of: aPath parameters: {
			            ('offset' -> position printString).
			            ('length' -> size printString) }.
	^ self execute: [ :http |
			  http
				  url: location;
				  numberOfRetries: 2;
				  beBinary;
				  get.
			  self check: http.
			  (http contents ifNil: [ '' ]) asByteArray ]
]

{ #category : 'operations' }
DsHdfsClient >> rename: aPath to: anotherPath [

	self
		truthOf: (self
				 send: #PUT
				 operation: 'RENAME'
				 on: aPath
				 parameters: { ('destination' -> anotherPath) })
		else: 'Cannot rename ' , aPath , ' to ' , anotherPath
]

{ #category : 'private' }
DsHdfsClient >> send: aMethod operation: anOperation on: aPath parameters: anArray [
	"Answer what the name node says, as a dictionary."

	^ self execute: [ :http |
			  http
				  url: (self urlFor: anOperation on: aPath parameters: anArray);
				  method: aMethod.
			  aMethod = #GET ifTrue: [ http numberOfRetries: 2 ].
			  http execute.
			  self check: http.
			  STONJSON fromString: http contents asString ]
]

{ #category : 'initialization' }
DsHdfsClient >> setUrl: aString user: anotherString [

	url := aString.
	user := anotherString
]

{ #category : 'operations' }
DsHdfsClient >> statusOf: aPath ifAbsent: aBlock [
	"Answer the dictionary that tells of the file or directory."

	^ [
		  (self
			   send: #GET
			   operation: 'GETFILESTATUS'
			   on: aPath
			   parameters: #(  )) at: 'FileStatus' ]
		  on: DsHdfsError
		  do: [ :error |
				  error isFileNotFound
					  ifTrue: [ aBlock value ]
					  ifFalse: [ error pass ] ]
]

{ #category : 'accessing' }
DsHdfsClient >> timeout [
	"How many seconds HDFS may stay silent."

	^ 60
]

{ #category : 'private' }
DsHdfsClient >> truthOf: aDictionary else: aString [
	"Some requests answer false and give no reason."

	(aDictionary at: 'boolean') ifFalse: [ DsHdfsError signal: aString ]
]

{ #category : 'accessing' }
DsHdfsClient >> url [

	^ url
]

{ #category : 'private' }
DsHdfsClient >> urlFor: anOperation on: aPath parameters: anArray [

	| address |
	address := url asZnUrl.
	address
		addPathSegment: 'webhdfs';
		addPathSegment: 'v1'.
	(aPath substrings: '/') do: [ :each | address addPathSegment: each ].
	address queryAt: 'op' put: anOperation.
	user ifNotNil: [ address queryAt: 'user.name' put: user ].
	anArray do: [ :each | address queryAt: each key put: each value ].
	^ address
]

{ #category : 'accessing' }
DsHdfsClient >> user [

	^ user
]

{ #category : 'operations' }
DsHdfsClient >> write: aStream size: size to: aPath [
	"The bytes of the stream become the file. They are read while they are sent."

	| location |
	location := self locationFor: 'CREATE' of: aPath parameters: { ('overwrite' -> 'true') }.
	self execute: [ :http |
			http
				url: location;
				reader: [ :stream | self answerFrom: stream ];
				entity: ((ZnStreamingEntity type: ZnMimeType applicationOctetStream length: size)
						 stream: aStream;
						 yourself);
				put.
			self check: http ]
]
