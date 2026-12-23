"
I answer the requests of WebHDFS that the library sends, from a dictionary, so that the tests need no Hadoop. I play the name node and the data node. The errors, and the characters of an address that I leave as they are, are those of Hadoop 3.4.

	hdfs := DsFakeHdfs start.
	[ (DsHdfs at: hdfs url) children ] ensure: [ hdfs stop ]
"
Class {
	#name : 'DsFakeHdfs',
	#superclass : 'Object',
	#instVars : [
		'files',
		'server'
	],
	#category : 'Distributed-Hadoop-Tests',
	#package : 'Distributed-Hadoop-Tests'
}

{ #category : 'instance creation' }
DsFakeHdfs class >> start [

	^ self new
		  start;
		  yourself
]

{ #category : 'private' }
DsFakeHdfs >> answer: aRequest [

	| operation path |
	operation := aRequest uri queryAt: 'op'.
	path := '/' , ('/' join: (aRequest uri pathSegments allButFirst: 2)).
	^ (#( 'OPEN' 'CREATE' ) includes: operation)
		  ifTrue: [ self bytes: aRequest operation: operation path: path ]
		  ifFalse: [ self perform: (operation asLowercase , ':request:') asSymbol with: path with: aRequest ]
]

{ #category : 'private' }
DsFakeHdfs >> bytes: aRequest operation: anOperation path: aPath [
	"The name node answers an address of the data node, which is here the same server."

	| bytes from |
	(anOperation = 'OPEN' and: [ (files at: aPath ifAbsent: [ nil ]) isNil ]) ifTrue: [ ^ self missing: aPath ].
	(aRequest uri queryAt: 'noredirect' ifAbsent: [ nil ]) ifNotNil: [
			^ self json: (Dictionary with: 'Location' -> (String streamContents: [ :stream |
							    stream << self url << '/webhdfs/v1' << (aPath copyReplaceAll: '%' with: '%25') << '?op=' << anOperation.
							    #( 'offset' 'length' ) do: [ :each |
								    (aRequest uri queryAt: each ifAbsent: [ nil ]) ifNotNil: [ :value | stream << '&' << each << '=' << value ] ] ])) ].
	anOperation = 'CREATE' ifTrue: [
			self mkdirs: (aPath copyUpToLast: $/) request: nil.
			files at: aPath put: (aRequest contents ifNil: [ '' ]) asByteArray.
			^ ZnResponse created: aRequest uri ].
	bytes := files at: aPath.
	from := (aRequest uri queryAt: 'offset') asInteger.
	^ ZnResponse ok:
		  (ZnEntity bytes: (bytes copyFrom: from + 1 to: (from + (aRequest uri queryAt: 'length') asInteger min: bytes size)))
]

{ #category : 'private' }
DsFakeHdfs >> childrenOf: aPath [

	^ (files keys select: [ :each | each ~= '/' and: [ (each copyUpToLast: $/) = (aPath withoutSuffix: '/') ] ]) asArray sort
]

{ #category : 'operations' }
DsFakeHdfs >> delete: aPath request: aRequest [

	(self childrenOf: aPath) ifNotEmpty: [ ^ self refuse: 'PathIsNotEmptyDirectoryException' message: aPath , ' is non empty' ].
	^ self truth: ((files includesKey: aPath) and: [
				   files removeKey: aPath.
				   true ])
]

{ #category : 'operations' }
DsFakeHdfs >> getfilestatus: aPath request: aRequest [

	(files includesKey: aPath) ifFalse: [ ^ self missing: aPath ].
	^ self json: (Dictionary with: 'FileStatus' -> (self statusOf: aPath named: ''))
]

{ #category : 'private' }
DsFakeHdfs >> json: aDictionary [

	^ ZnResponse ok: (ZnEntity json: (STONJSON toString: aDictionary))
]

{ #category : 'operations' }
DsFakeHdfs >> liststatus: aPath request: aRequest [

	(files includesKey: aPath) ifFalse: [ ^ self missing: aPath ].
	^ self json: (Dictionary with: 'FileStatuses' -> (Dictionary with:
				    'FileStatus' -> ((self childrenOf: aPath) collect: [ :each | self statusOf: each named: (each copyAfterLast: $/) ])))
]

{ #category : 'private' }
DsFakeHdfs >> missing: aPath [

	^ self refuse: 'FileNotFoundException' message: 'File does not exist: ' , aPath
]

{ #category : 'operations' }
DsFakeHdfs >> mkdirs: aPath request: aRequest [

	(aPath substrings: '/') inject: '' into: [ :parent :each |
			| path |
			path := parent , '/' , each.
			files at: path ifAbsentPut: [ nil ].
			path ].
	^ self truth: true
]

{ #category : 'private' }
DsFakeHdfs >> refuse: aClassName message: aString [

	| description |
	description := Dictionary with: 'exception' -> aClassName with: 'message' -> (String lf join: {
				                aString.
				                '	at a line of Java' }).
	^ (ZnResponse statusLine: ZnStatusLine notFound)
		  entity: (ZnEntity json: (STONJSON toString: (Dictionary with: 'RemoteException' -> description)));
		  yourself
]

{ #category : 'operations' }
DsFakeHdfs >> rename: aPath request: aRequest [

	| target |
	target := aRequest uri queryAt: 'destination'.
	((files includesKey: aPath) and: [ (files includesKey: target) not ]) ifFalse: [ ^ self truth: false ].
	files keys
		select: [ :each | each = aPath or: [ each beginsWith: aPath , '/' ] ]
		thenDo: [ :each | files at: target , (each allButFirst: aPath size) put: (files removeKey: each) ].
	^ self truth: true
]

{ #category : 'running' }
DsFakeHdfs >> start [

	files := Dictionary new.
	files at: '/' put: nil.
	server := ZnServer on: 0.
	server
		bindingAddress: NetNameResolver loopBackAddress;
		delegate: (ZnValueDelegate with: [ :request | self answer: request ]);
		start
]

{ #category : 'private' }
DsFakeHdfs >> statusOf: aPath named: aString [

	| bytes |
	bytes := files at: aPath.
	^ Dictionary newFromPairs: {
			  'pathSuffix'.
			  aString.
			  'type'.
			  (bytes ifNil: [ 'DIRECTORY' ] ifNotNil: [ 'FILE' ]).
			  'length'.
			  (bytes ifNil: [ 0 ] ifNotNil: [ bytes size ]).
			  'permission'.
			  '644'.
			  'modificationTime'.
			  1700000000000 }
]

{ #category : 'running' }
DsFakeHdfs >> stop [

	server stop
]

{ #category : 'private' }
DsFakeHdfs >> truth: aBoolean [

	^ self json: (Dictionary with: 'boolean' -> aBoolean)
]

{ #category : 'accessing' }
DsFakeHdfs >> url [

	^ 'http://localhost:' , server serverSocket port printString
]
